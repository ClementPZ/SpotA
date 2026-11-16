#!/usr/bin/env python3
"""SpotA, are pushes still going out.

Runs the check of supabase/migrations/20261116100000_push_health.sql now, then
prints the last seven checks, the daily ones included. Exits 1 when the newest
check is not ok, so it can sit in a shell `&&`.

Needs the service_role key, read from the environment and never written to
disk or printed. It starts with sb_secret_. Clement runs it, not Claude:

    export SUPABASE_SERVICE_ROLE='sb_secret_...'
    python3 scripts/push_health.py
"""

import json
import os
import sys
import urllib.error
import urllib.request

SUPABASE_URL = "https://drirmimfzehlmsgeryys.supabase.co"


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


def main():
    k = key()
    call("POST", "/rest/v1/rpc/check_push_health", k, {})
    rows = call(
        "GET",
        "/rest/v1/push_health?select=*&order=checked_at.desc&limit=7",
        k,
    )
    if not rows:
        die("no check came back, is the migration applied?")
    print("checked_at (UTC)      expected  sent  refused  ok")
    for r in rows:
        refused = "-" if r["http_refused"] is None else r["http_refused"]
        print(f"{r['checked_at'][:19]}  {r['expected']:>8}  {r['sent']:>4}  "
              f"{refused:>7}  {'ok' if r['ok'] else 'ALERT'}")
    if not rows[0]["ok"]:
        print("ALERT: spots should have pushed and none did, or a call from "
              "the base was refused. Read net._http_response and "
              "`supabase functions list` (HANDOFF, Traps).")
        sys.exit(1)


if __name__ == "__main__":
    main()
