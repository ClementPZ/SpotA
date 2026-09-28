#!/usr/bin/env python3
"""SpotA, archive then purge the test data.

The database still holds the author's own trials: dozens of players named
after him, DebugBot accounts and their spots. That is what an outside tester
would land on, so it goes before the closed test opens. Photos are downloaded
first, because a purge is not reversible.

Needs the service_role key, the only one that sees past RLS. It is read from
the environment and NEVER written to disk or printed:

    export SUPABASE_SERVICE_ROLE='...'
    python3 scripts/archive_and_purge.py archive
    python3 scripts/archive_and_purge.py purge --archive <dir> --confirm PURGE

The purge keeps `prompts` (hand-written, seeded by date) and drops everything
else, including the anonymous auth users. Re-paste seed_crew.sql afterwards,
the demo crew goes down with the rest.
"""

import argparse
import json
import os
import sys
import urllib.error
import urllib.request
from datetime import datetime
from pathlib import Path

SUPABASE_URL = "https://drirmimfzehlmsgeryys.supabase.co"
BUCKET = "spots"

# Deleted in this order, children before parents. `prompts` is deliberately
# absent: the dares are hand-written content, not test data.
TABLES = ["upvotes", "validations", "favorites", "spots", "players", "groups"]
# Dumped, wider than the purge list so the archive can be read back whole.
DUMPED = ["groups", "players", "prompts", "spots", "validations", "upvotes",
          "favorites"]


def die(msg):
    print(f"FAILED: {msg}", file=sys.stderr)
    sys.exit(1)


def service_key():
    # A pasted key can carry a line break in its middle. `.strip()` leaves that
    # one in place and urllib then refuses the header, so drop every whitespace.
    key = "".join(os.environ.get("SUPABASE_SERVICE_ROLE", "").split())
    if not key:
        die("SUPABASE_SERVICE_ROLE is not set. Export it, then re-run.")
    return key


def request(method, path, key, body=None, headers=None, raw=False):
    url = f"{SUPABASE_URL}{path}"
    data = json.dumps(body).encode() if body is not None else None
    h = {"apikey": key, "Authorization": f"Bearer {key}"}
    if data is not None:
        h["Content-Type"] = "application/json"
    h.update(headers or {})
    req = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(req) as resp:
            payload = resp.read()
            if raw:
                return payload, dict(resp.headers)
            text = payload.decode() or "null"
            return json.loads(text), dict(resp.headers)
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors="replace")[:400]
        # The key itself is never in the URL, so echoing both is safe.
        die(f"{method} {path} -> HTTP {e.code}. {detail}")
    except urllib.error.URLError as e:
        die(f"{method} {path} -> {e.reason}")


def select_all(table, key):
    """Every row of a table, paged: PostgREST caps a response at 1000."""
    rows, offset = [], 0
    while True:
        page, _ = request(
            "GET", f"/rest/v1/{table}?select=*&limit=1000&offset={offset}", key)
        rows.extend(page)
        if len(page) < 1000:
            return rows
        offset += 1000


def list_objects(key, prefix=""):
    """Every file in the bucket. The list API is one level deep, and the
    client writes {group_id}/{slot}/{uid}_spot.jpg, so this recurses."""
    found = []
    offset = 0
    while True:
        page, _ = request("POST", f"/storage/v1/object/list/{BUCKET}", key, {
            "prefix": prefix,
            "limit": 100,
            "offset": offset,
            "sortBy": {"column": "name", "order": "asc"},
        })
        for entry in page:
            name = entry["name"]
            full = f"{prefix}{name}" if not prefix else f"{prefix}/{name}"
            if entry.get("id") is None:      # a folder, not a file
                found.extend(list_objects(key, full))
            else:
                size = (entry.get("metadata") or {}).get("size")
                found.append({"path": full, "size": size})
        if len(page) < 100:
            return found
        offset += 100


def cmd_archive(args):
    key = service_key()
    stamp = datetime.now().strftime("%Y%m%d-%H%M")
    out = Path(args.out).expanduser() if args.out else \
        Path.home() / "Documents" / f"SpotA-archive-{stamp}"
    (out / "tables").mkdir(parents=True, exist_ok=True)
    (out / "photos").mkdir(parents=True, exist_ok=True)

    counts = {}
    for table in DUMPED:
        rows = select_all(table, key)
        (out / "tables" / f"{table}.json").write_text(
            json.dumps(rows, indent=2, ensure_ascii=False))
        counts[table] = len(rows)
        print(f"  {table}: {len(rows)} rows")

    objects = list_objects(key)
    print(f"  storage: {len(objects)} files")
    downloaded = 0
    for obj in objects:
        dest = out / "photos" / obj["path"]
        dest.parent.mkdir(parents=True, exist_ok=True)
        blob, _ = request(
            "GET", f"/storage/v1/object/{BUCKET}/{obj['path']}", key, raw=True)
        if not blob:
            die(f"empty download for {obj['path']}, archive is incomplete")
        dest.write_bytes(blob)
        downloaded += 1
        if downloaded % 10 == 0:
            print(f"    {downloaded}/{len(objects)}")

    manifest = {
        "taken_at": datetime.now().isoformat(timespec="seconds"),
        "project": SUPABASE_URL,
        "table_counts": counts,
        "objects": objects,
    }
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2))
    print(f"\nArchive complete: {out}")
    print(f"  {sum(counts.values())} rows, {downloaded} photos")
    print("Next: python3 scripts/archive_and_purge.py purge "
          f"--archive '{out}' --confirm PURGE")


def verify_archive(path):
    """A purge only runs behind a complete archive, checked file by file."""
    root = Path(path).expanduser()
    manifest_file = root / "manifest.json"
    if not manifest_file.is_file():
        die(f"no manifest.json in {root}, run the archive first")
    manifest = json.loads(manifest_file.read_text())
    for table in DUMPED:
        if not (root / "tables" / f"{table}.json").is_file():
            die(f"{table}.json missing from the archive")
    for obj in manifest["objects"]:
        f = root / "photos" / obj["path"]
        if not f.is_file() or f.stat().st_size == 0:
            die(f"{obj['path']} missing or empty in the archive")
    print(f"Archive verified: {len(manifest['objects'])} photos, "
          f"{sum(manifest['table_counts'].values())} rows on disk.")
    return manifest


def cmd_purge(args):
    if args.confirm != "PURGE":
        die("refusing to purge without --confirm PURGE")
    key = service_key()
    manifest = verify_archive(args.archive)

    live = list_objects(key)
    archived = {o["path"] for o in manifest["objects"]}
    extra = [o["path"] for o in live if o["path"] not in archived]
    if extra and not args.force:
        die(f"{len(extra)} file(s) uploaded since the archive, e.g. "
            f"{extra[0]}. Re-run the archive, or pass --force to drop them.")

    paths = [o["path"] for o in live]
    for i in range(0, len(paths), 100):
        batch = paths[i:i + 100]
        request("DELETE", f"/storage/v1/object/{BUCKET}", key,
                {"prefixes": batch})
        print(f"  storage: {min(i + 100, len(paths))}/{len(paths)} deleted")

    # PostgREST demands a filter on every delete. `created_at` is NOT NULL on
    # each of these tables, so this matches every row and nothing else.
    for table in TABLES:
        _, headers = request(
            "DELETE", f"/rest/v1/{table}?created_at=gte.1970-01-01", key,
            headers={"Prefer": "return=minimal,count=exact"})
        print(f"  {table}: {headers.get('Content-Range', '?')} deleted")

    # The anonymous accounts outlive their player row (players cascades FROM
    # auth.users, not the other way round). Left behind, they would show up as
    # dozens of ghost users in the dashboard.
    removed = 0
    while True:
        page, _ = request("GET", "/auth/v1/admin/users?per_page=200", key)
        users = page.get("users", []) if isinstance(page, dict) else page
        if not users:
            break
        for user in users:
            request("DELETE", f"/auth/v1/admin/users/{user['id']}", key)
            removed += 1
        print(f"  auth users: {removed} deleted")

    left = {t: len(select_all(t, key)) for t in DUMPED}
    print("\nPurge complete. Rows left:")
    for table, n in left.items():
        print(f"  {table}: {n}")
    print(f"  storage: {len(list_objects(key))} files")
    print("\nRe-paste supabase/seed/seed_crew.sql, the demo crew went with it.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="cmd", required=True)

    a = sub.add_parser("archive", help="download every photo and table")
    a.add_argument("--out", help="target folder, default ~/Documents/SpotA-archive-<date>")
    a.set_defaults(func=cmd_archive)

    p = sub.add_parser("purge", help="delete the test data, archive first")
    p.add_argument("--archive", required=True, help="folder produced by archive")
    p.add_argument("--confirm", default="", help="must be the word PURGE")
    p.add_argument("--force", action="store_true",
                   help="drop photos uploaded after the archive was taken")
    p.set_defaults(func=cmd_purge)

    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
