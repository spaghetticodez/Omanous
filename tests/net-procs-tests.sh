#!/bin/sh
# net-procs.py parse(): per-PID cumulative TCP bytes from `ss -tinp`.
# Any owned TCP socket with a tcp_info block counts (not only ESTAB);
# UDP, LISTEN and owner-less sockets contribute nothing.
#
# Run via tests/run-tests.sh, or directly: ./tests/net-procs-tests.sh

set -u

DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$DIR/.." && pwd)
. "$DIR/lib.sh"

TMPROOT="${TMPDIR:-/tmp}"
T=$(mktemp -d "$TMPROOT/omc-netprocs.XXXXXX")
trap 'rm -rf "$T"' EXIT INT TERM

python3 - "$ROOT/backend/net-procs.py" <<'PY'
import importlib.util, sys
spec = importlib.util.spec_from_file_location("net_procs", sys.argv[1])
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)

text = """\
State Recv-Q Send-Q Local Address:Port    Peer Address:Port Process
ESTAB 0      0      192.168.0.119:55478  17.188.143.87:443   users:(("firefox",pid=123,fd=44))
\t bbr wscale:7,10 rto:407 bytes_sent:3203 bytes_acked:3204 bytes_received:7818 segs_out:13
FIN-WAIT-2 0      0      192.168.0.119:40000 203.0.113.9:443 users:(("firefox",pid=123,fd=45))
\t bytes_sent:1000 bytes_received:2000
CLOSE_WAIT 0      0      192.168.0.119:40001 203.0.113.9:443 users:(("firefox",pid=123,fd=46))
\t bytes_sent:500 bytes_received:600
udp   ESTAB 0      0      192.168.0.119:51423 17.248.214.12:443   users:(("brave",pid=456,fd=69))
udp   ESTAB 0      0      192.168.0.119:34480 162.159.140.229:443   users:(("brave",pid=456,fd=34))
LISTEN 0      128     0.0.0.0:22   0.0.0.0:*   users:(("sshd",pid=789,fd=3))
ESTAB 0      0      10.0.0.2:5000 10.0.0.3:443
\t bytes_sent:999 bytes_received:999
"""
per_pid, names = mod.parse(text)
assert per_pid["123"] == {"s": 4703, "r": 10418}, per_pid
assert per_pid["789"] == {"s": 0, "r": 0}, per_pid  # LISTEN: no data counters
assert set(per_pid) == {"123", "789"}, per_pid  # UDP and owner-less sockets skipped
assert names == {"123": "firefox", "789": "sshd"}, names
PY
check_eq "net-procs: owned TCP in any state counted, UDP/LISTEN zero, owner-less skipped" "0" "$?"

finish
