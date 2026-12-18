#!/bin/sh
# nono-block-test.sh: does a nono profile with "network": {"block": true}
# still let a sandboxed program reach a loopback port opened for it?
# If so, a log reviewer using a local model could get no network but
# its model (see compartments.md, "Log review"). "nono why" says no,
# but it may just be reporting "block" itself, so this tries it.
#
# Run it by hand in a VM, outside every sandbox, not in CI: it needs
# nono and compart's installed profile. It starts its own HTTP server
# on a free loopback port, so it needs no model, and it touches the
# network only to check that "block" refuses an outside host.
#
# Usage: tests/nono-block-test.sh
#
# Like compart, it runs nono with the test's profile as the base,
# extending compart's shared profile, and opens the port with
# --open-port. It checks, with curl:
#   1. without block, the port works (else nothing below means much);
#   2. with block, an outside host is refused (block took effect);
#   3. with block, the port, opened with --open-port, and again with
#      the port also in the profile's open_port.
# 1 and 2 are checks; 3 is the answer, which it prints either way.
set -eu
[ -z "${NONO_CAP_FILE:-}${COMPART_KEY:-}" ] ||
  { echo "nono-block-test.sh: run this outside every sandbox." >&2; exit 2; }
dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=SCRIPTDIR/report.sh
. "$dir/report.sh"
report_begin nono-block-test "$dir/.."
server=""
trap 'report_on_exit; [ -z "$server" ] || kill "$server" 2> /dev/null || :; report_clean' EXIT

# A server on a port the kernel picks; it writes the port to a file.
python3 -I -c '
import http.server, sys
s = http.server.HTTPServer(("127.0.0.1", 0), http.server.SimpleHTTPRequestHandler)
with open(sys.argv[1], "w") as f:
    f.write(str(s.server_port))
s.serve_forever()' "$TMPDIR/port" > /dev/null 2>&1 &
server=$!
i=0
while [ ! -s "$TMPDIR/port" ] && [ "$i" -lt 50 ]; do
  sleep 0.1
  i=$((i + 1))
done
port="$(cat "$TMPDIR/port" 2> /dev/null)" || :
[ -n "$port" ] || { echo "FAIL: couldn't start a local HTTP server." >&2; exit 1; }
url="http://127.0.0.1:$port/"

printf '{}\n' > "$TMPDIR/open.json"
printf '{"network": {"block": true}}\n' > "$TMPDIR/block.json"
printf '{"network": {"block": true, "open_port": [%s]}}\n' "$port" > "$TMPDIR/block-port.json"

# reach PROFILE URL [CURL-OPTION...]: whether curl, under nono with
# PROFILE (extending compart's) and the port opened, gets any HTTP
# answer from URL.
reach() {
  r_profile="$1"
  r_url="$2"
  shift 2
  code="$(nono run -s --profile "$r_profile" --extends compart --open-port "$port" -- \
    curl -sS -m 10 -o /dev/null -w '%{http_code}' "$@" "$r_url" 2> /dev/null)" || :
  [ -n "$code" ] && [ "$code" != 000 ]
}

failed=0
echo "Local server: $url"
if reach "$TMPDIR/open.json" "$url" --noproxy '*'; then
  echo "PASS: without block, the opened port works."
else
  echo "FAIL: without block, the opened port doesn't work, so the answer below means little." >&2
  failed=$((failed + 1))
fi
if reach "$TMPDIR/block.json" https://example.org/; then
  echo "FAIL: with block, https://example.org/ was reachable, so block didn't take effect." >&2
  failed=$((failed + 1))
else
  echo "PASS: with block, https://example.org/ is refused."
fi
for p in block block-port; do
  if reach "$TMPDIR/$p.json" "$url" --noproxy '*'; then
    echo "ANSWER ($p.json): with block, the opened loopback port WORKS."
  else
    echo "ANSWER ($p.json): with block, the opened loopback port is REFUSED."
  fi
done
report_end "$failed" 2
