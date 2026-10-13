#!/usr/bin/env python3
"""SpotA, delete one player and everything that hangs off them.

Does what the delete-account Edge Function does for the caller, for somebody
else: the files in the `spots` bucket first, then the auth user, whose deletion
cascades through players to spots, reactions, comments, friendships, blocks and
reports. A dry run is the default and shows what would go.

Needs the service_role key, read from the environment and never written to
disk or printed. It starts with sb_secret_:

    export SUPABASE_SERVICE_ROLE='sb_secret_...'
    python3 scripts/delete_player.py Carolalavilal
    python3 scripts/delete_player.py Carolalavilal --confirm DELETE
"""

import argparse
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

SUPABASE_URL = "https://drirmimfzehlmsgeryys.supabase.co"
BUCKET = "spots"


def die(msg):
    print(f"FAILED: {msg}", file=sys.stderr)
    sys.exit(1)


def key():
    k = "".join(os.environ.get("SUPABASE_SERVICE_ROLE", "").split())
    if not k:
        die("SUPABASE_SERVICE_ROLE is not set. Export it, then re-run.")
    if not k.startswith("sb_secret_"):
        die("SUPABASE_SERVICE_ROLE must start with sb_secret_, a publishable "
            "key reads zero rows and raises nothing.")
    return k


def call(method, path, k, body=None):
    data = json.dumps(body).encode() if body is not None else None
    headers = {"apikey": k, "Authorization": f"Bearer {k}"}
    if data is not None:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(f"{SUPABASE_URL}{path}", data=data,
                                 headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read()
            return json.loads(raw) if raw else None
    except urllib.error.HTTPError as e:
        die(f"{method} {path} answered {e.code}: {e.read().decode()[:300]}")


def list_files(k, prefix):
    """Every file under a folder, recursively. A folder has no id."""
    found, offset = [], 0
    while True:
        page = call("POST", f"/storage/v1/object/list/{BUCKET}", k,
                    {"prefix": prefix, "limit": 100, "offset": offset})
        for entry in page:
            full = f"{prefix}/{entry['name']}"
            if entry.get("id") is None:
                found += list_files(k, full)
            else:
                found.append(full)
        if len(page) < 100:
            return found
        offset += 100


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("display_name")
    ap.add_argument("--confirm", help="pass DELETE to actually delete")
    args = ap.parse_args()
    k = key()

    name = urllib.parse.quote(args.display_name, safe="")
    players = call("GET", f"/rest/v1/players?select=id,display_name"
                          f"&display_name=ilike.{name}", k)
    if not players:
        die(f"no player named {args.display_name}.")
    if len(players) > 1:
        die(f"{len(players)} players match, refusing to guess: {players}")
    uid = players[0]["id"]
    print(f"Player: {players[0]['display_name']}  ({uid})")

    spots = call("GET", f"/rest/v1/spots?select=photo_url,selfie_url"
                        f"&player_id=eq.{uid}", k)
    paths = set()
    for s in spots:
        for p in (s.get("photo_url"), s.get("selfie_url")):
            if p:
                paths.add(p)
    paths.update(list_files(k, uid))
    print(f"Spots: {len(spots)}   Files in the bucket: {len(paths)}")

    if args.confirm != "DELETE":
        print("Dry run, nothing deleted. Add --confirm DELETE to go.")
        return

    paths = sorted(paths)
    for i in range(0, len(paths), 100):
        call("DELETE", f"/storage/v1/object/{BUCKET}", k,
             {"prefixes": paths[i:i + 100]})
    call("DELETE", f"/auth/v1/admin/users/{uid}", k)
    left = call("GET", f"/rest/v1/players?select=id&id=eq.{uid}", k)
    if left:
        die("the auth user went but the players row is still there.")
    print(f"Deleted: the account and {len(paths)} files. Verified: no players row left.")


if __name__ == "__main__":
    main()
