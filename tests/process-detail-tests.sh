#!/bin/sh
# process-detail.sh must never return a process's raw command line: argv
# carries tokens, passwords and URLs with credentials. It returns only the
# sanitized program name (app-meta.py safe_command semantics).
#
# Run via tests/run-tests.sh, or directly: ./tests/process-detail-tests.sh

set -u

DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$DIR/.." && pwd)
. "$DIR/lib.sh"

TMPROOT="${TMPDIR:-/tmp}"
T=$(mktemp -d "$TMPROOT/omc-detail.XXXXXX")
trap 'rm -rf "$T"' EXIT INT TERM

export OMCONTROL_DATA_DIR="$T"
export OMCONTROL_DB="$T/history.db"
export OMCONTROL_RUN_DIR="$T/run"

# Re-exec python with a custom argv[0] so the process is uniquely matchable
# by its command-line base name, while argv still carries a secret token.
cat >"$T/helper.py" <<'PY'
import os
os.execv("/usr/bin/python3", ["omc-secret-test", "-c",
                              "import time; time.sleep(2)", "SECRET-TOKEN-98765"])
PY

python3 "$T/helper.py" &
PID=$!
sleep 0.2
OUT=$(python3 "$ROOT/backend/process-detail.sh" omc-secret-test 2>"$T/err")
rc=$?
kill "$PID" 2>/dev/null
wait "$PID" 2>/dev/null

check_eq "detail: exits 0" "0" "$rc"
printf '%s' "$OUT" | python3 -c '
import json, sys
d = json.load(sys.stdin)
assert d["name"] == "omc-secret-test", d
assert len(d["pids"]) == 1, d
p = d["pids"][0]
assert "SECRET-TOKEN-98765" not in p["cmdline"], p["cmdline"]
assert p["cmdline"] == "omc-secret-test", p["cmdline"]
assert p["exe"].startswith("/usr/bin/python3"), p["exe"]
'
check_eq "detail: secret argv dropped, program name kept" "0" "$?"

finish
