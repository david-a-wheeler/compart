#!/bin/sh
# ci.sh: compart's checks: shellcheck, syntax checks, and tests of each
# command (with stand-ins for bwrap, pasta, and nono where they'd run).
# tests/compartment-test.sh, run by hand outside any sandbox, checks a
# real compartment.
#
# It needs shellcheck, dash, jq, git, python3, and flock (gawk
# optional).
#
# Usage: ./ci.sh
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

# Your own git safety settings (lib/make-git-safety-env) would beat the
# scratch git configs the tests below make.
unset GIT_CONFIG_COUNT

# shellcheck source=tests/report.sh
. "$SCRIPT_DIR/tests/report.sh"
report_begin ci "$SCRIPT_DIR"
tmp="$(mktemp -d)"
# A failed run keeps its scratch files for you to examine.
trap 'report_on_exit; report_clean "${tmp:?}"' EXIT
fail=0
failed() {
  echo "FAILED: $1" >&2
  fail=$((fail + 1))
}
step_name=""
step() {
  step_name="$1"
  echo
  echo "== $1 =="
}

step "awk lint (gawk --posix --lint)"
# Each .awk program must parse, with no lint warnings, using only POSIX
# awk. The --source rules come first, so gawk parses the program but
# runs none of it.
if command -v gawk > /dev/null; then
  for f in lib/*.awk; do
    if ! out="$(gawk --posix --lint --source 'BEGIN { exit } END { exit }' -f "$f" < /dev/null 2>&1)" || [ -n "$out" ]; then
      printf '%s\n' "$out" >&2
      failed "awk lint of $f (above)"
    fi
  done
else
  echo "Skipping the awk lint check: gawk isn't installed."
fi

# Every shell script here. The harnesses are POSIX sh fragments that
# compart sources.
SCRIPTS="install.sh uninstall.sh lib/compart.sh update-read-most-sites-profile.sh bin/compart bin/compart-log-review bin/compart-transcripts bin/compart-logs bin/compart-enter bin/compart-workspace bin/compart-git-check bin/compart-snapshot bin/compart-grant-check bin/compart-display bin/compart-display-copy bin/compart-display-clipboard lib/clipboard/wl-copy lib/clipboard/wl-paste lib/shims/systemd-run lib/shims/xdg-open lib/agy-login-check.sh lib/git-hook-passthrough lib/make-git-safety-env tests/compartment-test.sh tests/agent-network-test.sh tests/nono-block-test.sh tests/test_git_safety_env.sh harnesses/sh harnesses/claude harnesses/pi harnesses/goose harnesses/gemini harnesses/agy harnesses/agy-gui harnesses/agy-ide"

step "shellcheck"
# shellcheck disable=SC2086
shellcheck -x -s sh $SCRIPTS || failed "$step_name"

step "dash -n"
for f in $SCRIPTS; do
  dash -n "$f" || failed "$f"
done

step "python"
for f in lib/new-session-keyring bin/compart-display-watch lib/clipboard/clipboard.py lib/snapshot-feed.py lib/transcript-copy.py lib/log-read.py tests/compartment-sweep.py tests/net-probe.py tests/display-watch-test.py; do
  python3 -m py_compile "$f" || failed "$f (py_compile)"
done
# new-session-keyring runs its command, and passes on its exit status.
status=0
lib/new-session-keyring sh -c 'exit 5' || status=$?
[ "$status" = 5 ] || failed "new-session-keyring's exit status ($status)"
# compart-display-watch notices each change to a clipboard.
python3 -I tests/display-watch-test.py || failed "tests/display-watch-test.py"

step "compart's shared profile (profiles/compart.json)"
# The profile's name must match its file, since compart passes it by
# name (--extends compart) on every launch.
jq -e '.meta.name == "compart"' profiles/compart.json > /dev/null ||
  failed "profiles/compart.json meta.name"
# Every network entry is a host, or a host with endpoint rules that each
# name a method and a path (nono default-denies anything else on it).
jq -e '.network.allow_domain | length > 0 and all(
    (type == "string") or
    (type == "object" and (.domain | type == "string") and
      (.endpoints | length > 0) and
      all(.endpoints[]; (.method | type == "string") and (.path | startswith("/")))))' \
  profiles/compart.json > /dev/null || failed profiles/compart.json
jq -e '.network.deny_domain | length > 0 and all(type == "string")' \
  profiles/compart.json > /dev/null || failed "profiles/compart.json deny_domain"
# The broad profile is many GET- and HEAD-only "*.<tld>" entries.
jq -e '.meta.name == "compart-read-most-sites" and (.network.allow_domain | length > 1000 and all(
    (.domain | test("^[*][.][a-z0-9-]+$")) and
    ([.endpoints[].method] | sort == ["GET", "HEAD"])))' \
  profiles/compart-read-most-sites.json > /dev/null || failed profiles/compart-read-most-sites.json
# compart-loopback opens only port 0 (for listening) and one range,
# the same range compart keeps forwarded ports out of.
eph="$(sed -n 's/^eph_[lh][oi]=\([0-9]*\)$/\1/p' bin/compart | tr '\n' ' ')"
jq -e --arg eph "$eph" '.meta.name == "compart-loopback" and
    (keys == ["meta", "network"]) and (.network | keys == ["listen_port", "open_port_range"]) and
    .network.listen_port == [0] and
    ((.network.open_port_range | length) == 1) and
    ("\(.network.open_port_range[0][0]) \(.network.open_port_range[0][1]) " == $eph)' \
  profiles/compart-loopback.json > /dev/null || failed "profiles/compart-loopback.json (or compart's eph_lo and eph_hi)"
jq -e '.extends == "nolabs-ai/claude" and (.network.allow_domain | length > 0)' \
  profiles/compart-claude.json > /dev/null || failed profiles/compart-claude.json
# Claude's login: nono captures the real tokens (oauth_capture), and the
# shared credentials file, which Claude may write, holds the phantoms.
jq -e '.filesystem.allow[0] as $creds | .credential_providers.claude_code.type == "oauth_capture" and
    (.credential_providers.claude_code.credential_store.path | startswith($creds + "/")) and
    (.credential_routes[0].provider == "claude_code")' \
  profiles/compart-claude.json > /dev/null || failed "profiles/compart-claude.json oauth_capture"
# nono swaps phantoms only on the route it picks for a request, and
# picks the first matching route by name, so the oauth route must sort
# before nono's "_ep_HOST" routes from allow_domain (see compartments.md,
# "Claude's login").
for f in profiles/*.json; do
  jq -e '.credential_routes // [] | all(.name < "_ep_")' "$f" > /dev/null ||
    failed "$f credential route name sorts after nono's _ep_ routes"
done
# Gemini's login: nono captures the real tokens, the file Gemini
# writes holds the phantoms, and the real token works only where the
# route's endpoint policy allows (see compartments.md, "Gemini's login").
jq -e '.credential_providers.gemini_google as $p | $p.type == "oauth_capture" and
    ($p.credential_store.path == "$HOME/.gemini/oauth_creds.json") and
    (.credential_routes | length == 1 and .[0].provider == "gemini_google" and
      .[0].endpoint_policy.default.decision == "deny")' \
  profiles/compart-gemini.json > /dev/null || failed "profiles/compart-gemini.json oauth_capture"
jq -e '.credential_providers.agy_google.type == "oauth_capture" and
    (.credential_routes | length == 1 and .[0].provider == "agy_google" and
      .[0].endpoint_policy.default.decision == "deny")' \
  profiles/compart-agy.json > /dev/null || failed "profiles/compart-agy.json oauth_capture"
# No profile of ours grants nono's state (which holds the real tokens),
# apt's credentials (auth.conf and auth.conf.d, so we grant /etc/apt's
# other parts one by one), or anything above them.
for p in $(jq -r '.filesystem // {} | to_entries[] | select(.key != "deny" and .key != "bypass_protection") | .value[]' profiles/*.json); do
  # Literal "$HOME", as the profiles write it.
  # shellcheck disable=SC2016
  for secret in '$HOME/.local/state/nono' \
    /etc/apt/auth.conf /etc/apt/auth.conf.d; do
    case "$secret/" in
      "${p%/}"/*) failed "a nono profile grants $p, which holds $secret" ;;
    esac
  done
done
# nono doesn't mediate connecting to a Unix socket by path on Linux
# unless a profile says so, and every profile compart uses must.
for f in profiles/compart.json profiles/compart-sh.json; do
  jq -e '.linux.af_unix_mediation == "pathname"' "$f" > /dev/null ||
    failed "$f doesn't turn on nono's socket mediation"
done
# nono itself can check the packs' grants too, where it and the packs
# are installed (not in GitHub's CI).
if command -v nono > /dev/null && nono profile list 2> /dev/null > "$tmp/nono-profiles" && grep -q 'nolabs-ai/pi' "$tmp/nono-profiles"; then
  for prof in ./profiles/compart-claude.json ./profiles/compart-sh.json nolabs-ai/pi; do
    for secret in "$HOME/.local/state/nono"; do
      # Captured first: nono aborts if its reader closes the pipe early.
      why="$(nono why --profile "$prof" --path "$secret" --op read 2> /dev/null || :)"
      printf '%s\n' "$why" | head -n 1 | grep -qx DENIED ||
        failed "nono profile $prof grants $secret"
    done
  done
else
  echo "Skipping nono's own check of the profiles' grants: nono or its packs aren't installed."
fi
jq -e '.extends == "linux-host-compat" and .workdir.access == "readwrite" and
    ((.filesystem.bypass_protection // []) - .filesystem.read_file == []) and
    ([.filesystem.read_file[] | select(test("bash_history"))] == [])' \
  profiles/compart-sh.json > /dev/null || failed profiles/compart-sh.json
step "workspaces (compart-workspace, compart-enter --dry-run, compart)"
# A fake HOME with projects/, sensitive/, and directories outside both,
# without needing bwrap. Its workspaces can't be in TMPDIR when that's
# in a dossier or /tmp, since workspace-forbidden refuses both. So
# outside a sandbox, it's in ~/.local/state/compart/ci.sh (which no
# agent can write, either); with no dossier, in the repo's .tmp/ci.sh
# (e.g., in GitHub's CI, where no agent runs).
case "$TMPDIR" in
  */.local/state/compart/dossiers/* | /tmp/*)
    if [ -z "${COMPART_KEY:-}${NONO_CAP_FILE:-}" ] && [ "${TMPDIR#/tmp/}" = "$TMPDIR" ]; then
      wsbase="$HOME/.local/state/compart/ci.sh"
    else
      wsbase="$SCRIPT_DIR/.tmp/ci.sh"
    fi
    mkdir -p "$wsbase"
    wst="$(mktemp -d "$wsbase/XXXXXX")"
    report_track "$wst"
    ;;
  *)
    wst="$TMPDIR/ws"
    mkdir "$wst"
    ;;
esac
trap 'report_on_exit; report_clean "${tmp:?}" "${wst:?}"' EXIT
fh="$wst/home"
mkdir -p "$fh/projects/p1/sub" "$fh/sensitive/s1" "$fh/other" "$fh/junk/sub" "$fh/.claude" "$fh/.ssh"
: > "$fh/.claude/CLAUDE.md"
fhp="$(cd "$fh" && pwd -P)"
wsenv() {
  env -u CLAUDE_CONFIG_DIR -u COMPART_KEY -u XDG_STATE_HOME -u XDG_CONFIG_HOME -u NONO_LOG_FILE HOME="$fh" XDG_RUNTIME_DIR=/run/user/9 \
    COMPART_SITE_DIR="$wst/site" "$@"
}
# compart-enter needs a nono profile, so a stand-in nono shows these:
# "plain" grants nothing, and the rest are for the tests of grants
# below. enter runs compart-enter with it, as wsenv would. It also accepts
# any file whose name ends in .json that holds valid JSON, since a
# session's compart asks nono to show its policy's nono-profile.json
# (see review(), below). Real nono checks more than JSON validity; the
# tests of a profile nono can't read give the stand-in their own
# behavior (search for "nbin" below).
mkdir -p "$wst/np-bin"
{
  printf '#!/bin/sh\ncase "$3" in\n'
  printf '  good) echo %s ;;\n' "'{\"filesystem\": {\"grants\": [{\"access\": \"readwrite\", \"type\": \"directory\", \"path\": \"$fh/.newtool\"}, {\"access\": \"readwrite\", \"type\": \"directory\", \"path\": \"$fh/.cache\"}, {\"access\": \"readwrite\", \"type\": \"directory\", \"path\": \"$fhp/projects/p1\"}, {\"access\": \"readwrite\", \"type\": \"directory\", \"path\": \"/dev/shm\"}, {\"access\": \"read\", \"type\": \"directory\", \"path\": \"$fh/.readonly\"}, {\"access\": \"read\", \"type\": \"directory\", \"path\": \"/run\"}]}}'"
  printf '  holdsws) echo %s ;;\n' "'{\"filesystem\": {\"grants\": [{\"access\": \"readwrite\", \"type\": \"directory\", \"path\": \"$fhp/projects\"}]}}'"
  printf "  nogrants) echo '{}' ;;\n"
  printf "  plain) echo '{\"filesystem\": {\"grants\": []}}' ;;\n"
  printf '  *.json) jq -e . "$3" > /dev/null || exit 1 ;;\n'
  printf '  *) exit 1 ;;\nesac\n'
} > "$wst/np-bin/nono"
chmod 755 "$wst/np-bin/nono"
enter() { wsenv PATH="$wst/np-bin:$PATH" "$SCRIPT_DIR/bin/compart-enter" "$@"; }
# A copy of compart whose compart-enter runs stub-enter, from PATH, as
# each test gives it: e.g., a stand-in that prints its arguments.
mkdir -p "$wst/site" "$wst/c"
cp -R bin lib harnesses "$wst/c/"
printf '#!/bin/sh\nexec stub-enter "$@"\n' > "$wst/c/bin/compart-enter"
cbin="$wst/c/bin"
# run_ws DIR COMMAND [ARG...]: run one of this repo's scripts in DIR.
run_ws() {
  (cd "$1" && shift && wsenv "$SCRIPT_DIR/bin/$@")
}
cinfo() { wsenv bin/compart-workspace "$@"; }
compart_dry() { (cd "$1" && enter --dry-run --nono-profile plain cmd 'a b'); }
# prep sets a workspace up for a later test: it only needs the dossier,
# so it discards both streams. prepare reports on stderr what it did and
# noted; the tests of that report call run_ws directly and capture it.
prep() { run_ws "$1" compart-workspace prepare --yes > /dev/null 2>&1; }
central="$fhp/.local/state/compart/dossiers"
# key DIR, dos DIR: what workspace DIR's key and dossier should be: its
# real path, without the first "/", with each "/" as "%".
key() { (cd "$1" && pwd -P) | cut -c 2- | tr '/' '%'; }
dos() { printf '%s/%s\n' "$central" "$(key "$1")"; }

# The workspace is the directory itself, wherever it is, and so is its
# dossier's key.
for d in "$fh/projects/p1" "$fh/projects/p1/sub" "$fh/sensitive/s1" "$fh/other"; do
  [ "$(cinfo root "$d")" = "$(cd "$d" && pwd -P)" ] || failed "workspace root of $d"
  [ "$(cinfo key "$d")" = "$(key "$d")" ] || failed "workspace key of $d"
  [ "$(cinfo dossier "$d")" = "$(dos "$d")" ] || failed "workspace dossier of $d"
done
# Some shells (e.g., bash) keep a leading "//" in pwd -P, though on
# Linux it means "/"; a workspace's key mustn't depend on it.
if command -v bash > /dev/null; then
  d="$(cd "$fh/projects/p1" && pwd -P)"
  k="$(wsenv bash -c 'cd "/$1" && exec bash "$2" key' x "$d" "$SCRIPT_DIR/bin/compart-workspace")"
  [ "$k" = "$(key "$d")" ] || failed "a leading // gave the workspace another key: $k"
fi
d1="$(dos "$fh/projects/p1")"
cinfo bogus "$fh/other" 2> /dev/null && failed "compart-workspace accepted a bad command"

# Refusals: ~ and above it, the forbidden patterns, a path with a "%"
# (two paths would share a dossier), and an unwritable workspace (the
# last only when not root, who can write anything).
mkdir -p "$fh/projects/a%b"
for d in "$fh" "$fh/.." / "$fh/projects" "$fh/sensitive" "$fh/.ssh" "$fh/.claude" "$fh/projects/a%b"; do
  cinfo root "$d" > /dev/null 2>&1 && failed "workspace allowed in $d"
  prep "$d" && failed "prepare allowed $d"
done
cinfo root "$fh/junk" > /dev/null || failed "workspace refused in ~/junk"
mkdir -p "$fh/ro"
chmod 555 "$fh/ro"
if [ "$(id -u)" -ne 0 ]; then
  prep "$fh/ro" && failed "prepare allowed an unwritable workspace"
fi
chmod 755 "$fh/ro"

# prepare asks before it makes a dossier, and with no terminal to ask
# on, it refuses (setsid gives it none); --yes doesn't ask. It makes
# the dossier, records the workspace, says so only the first time, and
# notes a directory that isn't a git repository's top.
(cd "$fh/projects/p1" && wsenv setsid -w "$SCRIPT_DIR/bin/compart-workspace" prepare > /dev/null 2>&1) &&
  failed "prepare made a dossier without asking"
[ ! -e "$d1" ] || failed "prepare refused but made the dossier anyway"
out="$(run_ws "$fh/projects/p1" compart-workspace prepare --yes 2>&1)" || failed "prepare ran"
case "$out" in *created*) ;; *) failed "prepare said it created the dossier: $out" ;; esac
case "$out" in *"if you moved"*) failed "prepare noted a possible move, with no dossier left behind: $out" ;; esac
case "$out" in *"extends        compart-read-most-sites"*) ;; *) failed "prepare showed the new policy: $out" ;; esac
case "$out" in *"no .git"*) ;; *) failed "prepare noted there's no .git: $out" ;; esac
for d in state logs policy git inbox outbox; do
  [ -d "$d1/$d" ] || failed "prepare made the dossier's $d"
done
[ "$(stat -c %a "$d1")" = 700 ] || failed "prepare made the dossier mode 700"
[ "$(stat -c %a "$central")" = 700 ] || failed "prepare made the dossiers' directory mode 700"
[ "$(cat "$d1/workspace")" = "$fhp/projects/p1" ] || failed "prepare recorded the workspace"
[ "$(run_ws "$fh/projects/p1" compart-workspace prepare 2> /dev/null)" = "$d1" ] ||
  failed "prepare printed the dossier"
# Quiet on stderr; stdout still prints the dossier path, as ever.
[ -z "$(run_ws "$fh/projects/p1" compart-workspace prepare --yes 2>&1 > /dev/null)" ] ||
  failed "prepare was quiet the second time"
prep "$fh/projects/p1/sub" || failed "prepare made a dossier for a subdirectory"

# A dossier that isn't a directory you own (here, a symlink) is refused.
mkdir -p "$fh/projects/p3" "$wst/elsewhere"
ln -s "$wst/elsewhere" "$(dos "$fh/projects/p3")"
prep "$fh/projects/p3" && failed "prepare used a symlinked dossier"
rm "$(dos "$fh/projects/p3")"
prep "$fh/sensitive/s1"

# The dry run binds the private ~/.claude from the dossier's state.
out="$(compart_dry "$fh/projects/p1")"
[ "$(printf '%s\n' "$out" | head -n 1)" = "key: $(key "$fh/projects/p1")" ] || failed "compartment key"
printf '%s\n' "$out" | tail -n 4 | tr '\n' '|' | grep -qx -- "--|$SCRIPT_DIR/lib/new-session-keyring|cmd|a b|" ||
  failed "compartment command passthrough"
# Its hostname is "c-" and at most 8 characters of the workspace's name,
# with no character a hostname can't have, and no trailing hyphen.
printf '%s\n' "$out" | tr '\n' '|' | grep -qF -- "|--unshare-uts|--hostname|c-p1|" || failed "compartment hostname"
mkdir -p "$fh/projects/,My_Long.Project"
compart_dry "$fh/projects/,My_Long.Project" | tr '\n' '|' | grep -qF -- "|--hostname|c-My-Long|" ||
  failed "compartment hostname of a long name"
# /tmp is the compartment's own, in its dossier, and so is TMPDIR,
# whatever TMPDIR was; nothing in the workspace (which its agent
# controls, e.g., a .tmp that's a symlink) is mounted at /tmp.
ln -s "$d1/policy" "$fh/projects/p1/.tmp"
(cd "$fh/projects/p1" && TMPDIR="$fh" enter --dry-run --nono-profile plain cmd) |
  tr '\n' '|' > "$tmp/dry"
grep -qF -- "|--setenv|TMPDIR|/tmp|" "$tmp/dry" || failed "compartment TMPDIR is /tmp"
grep -qF -- "|--bind|$d1/state/tmp|/tmp|" "$tmp/dry" || failed "compartment /tmp is in the dossier"
grep -qF -- ".tmp|" "$tmp/dry" && failed "compartment mounts something from a .tmp"
rm "$fh/projects/p1/.tmp"
printf '%s\n' "$out" | grep -qx "$d1/state/.*%.claude" ||
  failed "compartment private ~/.claude"
printf '%s\n' "$out" | grep -qx -- '--ro-bind' || failed "compartment read-only CLAUDE.md"
# Paths nono's packs grant read-write but no compartment may write for
# another: read-only if they exist, and skipped (so nono can't grant
# them) if they don't.
mkdir -p "$fh/.config/nono/profile-drafts"
: > "$fh/.claude.json.lock"
compart_dry "$fh/projects/p1" | tr '\n' '|' > "$tmp/dry"
for f in .config/nono/profile-drafts .claude.json.lock; do
  grep -qF -- "|--ro-bind|$fh/$f|$fh/$f|" "$tmp/dry" || failed "compartment read-only ~/$f"
done
grep -qF -- "$fh/.claude.lock" "$tmp/dry" && failed "compartment bound a missing ~/.claude.lock"
rm -r "$fh/.config/nono" "$fh/.claude.json.lock"
# Before binding a shared path inside a private one, a launch (or
# --tidy) removes what the compartment's copy shouldn't keep there: an
# empty placeholder for a path that's gone, or of the wrong kind, and
# any symlink. The compartment's own files stay.
mkdir -p "$fh/.pi/agent" "$fh/run"
echo '{}' > "$fh/.pi/agent/settings.json"
piagent="$d1/state/$(printf '%s' "${fh#/}/.pi/agent" | tr '/' '%')"
mkdir -p "$piagent/extensions"
: > "$piagent/settings.json"
: > "$piagent/models.json"
echo mine > "$piagent/themes"
ln -s /etc/passwd "$piagent/skills"
(cd "$fh/projects/p1" && wsenv env XDG_RUNTIME_DIR="$fh/run" "$SCRIPT_DIR/bin/compart-enter" --tidy) ||
  failed "compart-enter --tidy"
[ "$(cd "$piagent" && ls -A | tr '\n' ' ')" = "settings.json themes " ] ||
  failed "compart-enter --tidy left: $(ls -A "$piagent" | tr '\n' ' ')"
rm -r "$fh/.pi" "$fh/run"
# Its own /dev, /run, and keyring, and no list of our keys.
dry="$(printf '%s\n' "$out" | tr '\n' '|')"
for want in "|--dev|/dev|--bind|/dev/shm/${d1##*/}|/dev/shm|" "|--tmpfs|/run|" "|--perms|0700|--dir|/run/user/9|" \
  "|--ro-bind|$d1/state/no-listener.sock|/run/nscd/socket|" \
  "|--ro-bind|$d1/state/no-listener.sock|/run/dbus/system_bus_socket|" "|--dev-bind|/dev/null|/proc/keys|" "|--dev-bind|/dev/null|/proc/key-users|" \
  "|--|$SCRIPT_DIR/lib/new-session-keyring|cmd|a b|"; do
  case "$dry" in *"$want"*) ;; *) failed "compartment arguments lack $want" ;; esac
done
# Other workspaces aren't there: nothing in ~/projects is bound but this
# workspace and its dossier's inbox, outbox, and logs.
[ -z "$(printf '%s' "$dry" | tr '|' '\n' | grep "^$fhp/projects" |
  grep -v "^$fhp/projects/p1\(/\|\$\)\|^$d1/")" ] ||
  failed "compartment binds another workspace: $dry"
case "$dry" in
  *"|--bind|$fhp/projects/p1|$fhp/projects/p1|--bind|$d1/inbox|$d1/inbox|--bind|$d1/outbox|$d1/outbox|--bind|$d1/logs|$d1/logs|--ro-bind|$d1/policy|$d1/policy|"*) ;;
  *) failed "compartment doesn't bind its workspace and its dossier's inbox, outbox, and logs: $dry" ;;
esac
# /run is empty but for what compartment-paths lists, after the tmpfs.
case "$dry" in *"|--tmpfs|/run|"*"|--bind|"*"run%user%9%cc-socks|/run/user/9/cc-socks|"*) ;;
  *) failed "compartment binds cc-socks after its own /run" ;; esac
# Each directory the harness's profile lets agents write is private by
# default, unless compartment-paths covers it; a grant holding the
# workspace, or a profile nono can't show, stops the launch. A stand-in
# nono shows profiles "good" and "holdsws".
mkdir -p "$fh/.newtool"
npdry() { (cd "$fh/projects/p1" && enter --dry-run --nono-profile "$1" cmd 2>&1) | tr '\n' '|'; }
npout="$(npdry good)"
newtool="$d1/state/$(printf '%s' "${fh#/}/.newtool" | tr '/' '%')"
case "$npout" in *"|--bind|$newtool|$fh/.newtool|"*) ;; *) failed "an uncovered writable directory isn't private: $npout" ;; esac
[ "$(printf '%s' "$npout" | grep -o "|$fh/.cache|" | wc -l)" -eq 1 ] || failed "a covered writable directory was mounted twice: $npout"
case "$npout" in *"%.readonly|"*) failed "a read-only grant was made private: $npout" ;; esac
npdry holdsws | grep -q "holds the workspace" || failed "a grant holding the workspace didn't stop the launch"
npdry missing | grep -q "not starting" || failed "a profile nono can't show didn't stop the launch"
npdry nogrants | grep -q "not starting" || failed "a profile with no grant list didn't stop the launch"
# A profile --nono-extends adds is part of the view too; a bad name stops it.
case "$( (cd "$fh/projects/p1" && enter --dry-run --nono-profile plain --nono-extends good cmd 2>&1) | tr '\n' '|')" in
  *"|--bind|$newtool|$fh/.newtool|"*) ;;
  *) failed "compart-enter didn't show what --nono-extends grants" ;;
esac
(cd "$fh/projects/p1" && enter --dry-run --nono-profile plain --nono-extends 'a b' cmd > /dev/null 2>&1) &&
  failed "compart-enter took a bad --nono-extends"
# The compartment's view starts empty and binds in only the grants:
# read-only ones read-only, an uncovered writable directory as a
# private copy (as before), and the workspace after them. It needs the
# profile.
avout="$npout"
case "$avout" in *"|--dev-bind|/|/|"*) failed "the view binds the whole filesystem: $avout" ;; esac
case "$avout" in *"|--unshare-pid|--proc|/proc|"*) ;; *) failed "the view lacks its own /proc: $avout" ;; esac
case "$avout" in *"|--ro-bind-try|$fh/.readonly|$fh/.readonly|"*) ;; *) failed "the view doesn't bind a read grant read-only: $avout" ;; esac
case "$avout" in *"|--bind|$newtool|$fh/.newtool|"*) ;; *) failed "the view doesn't make a writable directory private: $avout" ;; esac
case "$avout" in *"|$fh/.readonly|"*"|--bind|$fhp/projects/p1|$fhp/projects/p1|"*) ;; *) failed "the view binds the workspace before the grants: $avout" ;; esac
case "$avout" in *"|--bind-try|$fh/.local/state/compart/claude-credentials|"*) ;; *) failed "the view doesn't bind what's shared on purpose: $avout" ;; esac
case "$avout" in *"-bind-try|/run|"*) failed "the view binds back the VM's /run: $avout" ;; esac
# SSSD's socket gets the stand-in too.
case "$avout" in *"|--ro-bind|$d1/state/no-listener.sock|/var/lib/sss/pipes/nss|"*) ;; *) failed "the view lacks SSSD's stand-in socket: $avout" ;; esac
# glibc reaches nscd through /var/run, so its symlink must be there
# (where we can list /var, as compart-enter can outside a sandbox).
if [ -L /var/run ] && ls /var > /dev/null 2>&1; then
  case "$avout" in *"|--symlink|$(readlink /var/run)|/var/run|"*) ;; *) failed "the view lacks the /var/run symlink: $avout" ;; esac
fi
(cd "$fh/projects/p1" && enter --dry-run cmd 2>&1) |
  grep -q "needs --nono-profile" || failed "compart-enter started without a profile"
# --tidy builds no view, so it needs no profile.
(cd "$fh/projects/p1" && wsenv XDG_RUNTIME_DIR="$fh/run" "$SCRIPT_DIR/bin/compart-enter" --tidy) ||
  failed "compart-enter --tidy needed a profile"
rm -r "$fh/.newtool"
# The network namespace: pasta forwards nothing, unless asked.
printf '%s\n' "$out" | sed -n 2p | grep -qx pasta || failed "compartment runs under pasta"
for opt in --tcp-ports --udp-ports --udp-ns --tcp-ns --map-host-loopback --map-guest-addr; do
  printf '%s\n' "$out" | tr '\n' '|' | grep -qF -- "|$opt|none|" || failed "compartment pasta $opt none"
done
(cd "$fh/projects/p1" && enter --dry-run --nono-profile plain \
  --forward-port 8089 --forward-port 8090 cmd) | tr '\n' '|' |
  grep -qF -- "|--tcp-ns|8089,8090|" || failed "compartment forwards ports"
(cd "$fh/projects/p1" && enter --dry-run --nono-profile plain \
  --forward-port 80x cmd) > /dev/null 2>&1 && failed "compartment forwarded a bad port"
(cd "$fh/projects/p1" && enter --dry-run --nono-profile plain \
  --expose-port 3000 --expose-port 4000 cmd) | tr '\n' '|' |
  grep -qF -- "|--tcp-ports|127.0.0.1/3000,4000|--host-lo-to-ns-lo|" || failed "compartment exposes ports"
for bad in 80x 010 ''; do
  (cd "$fh/projects/p1" && enter --dry-run --nono-profile plain \
    --expose-port "$bad" cmd) > /dev/null 2>&1 && failed "compartment exposed the port '$bad'"
done
# The display's socket directory is bound read-only; only absolute.
(cd "$fh/projects/p1" && enter --dry-run --nono-profile plain \
  --display-dir /run/user/9/d/socket cmd) | tr '\n' '|' |
  grep -qF -- "|--ro-bind|/run/user/9/d/socket|/run/user/9/d/socket|--setenv|COMPART_DISPLAY_DIR|/run/user/9/d/socket|--ro-bind|$SCRIPT_DIR/lib/clipboard|$SCRIPT_DIR/lib/clipboard|--ro-bind|$SCRIPT_DIR/lib/shims|$SCRIPT_DIR/lib/shims|--setenv|PATH|$SCRIPT_DIR/lib/clipboard:$SCRIPT_DIR/lib/shims:" ||
  failed "compartment binds the display directory read-only, and lib/clipboard and lib/shims first in PATH"
# Without a display, lib/shims is first in PATH.
(cd "$fh/projects/p1" && enter --dry-run --nono-profile plain cmd) | tr '\n' '|' |
  grep -qF -- "|--ro-bind|$SCRIPT_DIR/lib/shims|$SCRIPT_DIR/lib/shims|--setenv|PATH|$SCRIPT_DIR/lib/shims:" ||
  failed "compartment puts lib/shims first in PATH"
(cd "$fh/projects/p1" && enter --dry-run --nono-profile plain \
  --display-dir d/socket cmd) > /dev/null 2>&1 && failed "compartment took a relative display directory"
# --ephemeral: every writable directory bound in is an overlay instead,
# whose writes go to a tmpfs.
eph="$( (cd "$fh/projects/p1" && enter --dry-run --ephemeral --nono-profile plain cmd) | tr '\n' '|')"
printf '%s' "$eph" | grep -qE -- '\|--overlay-src\|[^|]*/state/tmp\|--tmp-overlay\|/tmp\|' &&
  printf '%s' "$eph" | grep -qE -- '\|--overlay-src\|[^|]*p1/logs\|--tmp-overlay\|' &&
  printf '%s' "$eph" | grep -qF -- "|--tmp-overlay|$fh/.local/state/nono/audit|" &&
  ! printf '%s' "$eph" | grep -qE -- '\|--bind\|[^|]*(p1/state|p1/logs|/\.local/state/nono)[/|]' ||
  failed "compartment --ephemeral: $eph"
(cd "$fh/projects/p1" && enter --dry-run --nono-profile plain cmd) | grep -qx -- '--overlay-src' &&
  failed "compartment made an overlay without --ephemeral"
# --ephemeral keeps a fresh /dev/shm (nothing outlives the session);
# without it, the compartment binds its own RAM-backed directory.
printf '%s' "$eph" | grep -qF -- "|--dev|/dev|--tmpfs|/dev/shm|" ||
  failed "compartment --ephemeral didn't keep a fresh /dev/shm: $eph"

# compart's command line, with a stand-in stub-enter that prints its
# arguments: nono's options for the workspace (the inbox read-only, the
# outbox read-write, and local ports), and compart-enter's.
d1="$d1"
[ -d "$d1/inbox" ] && [ -d "$d1/outbox" ] || failed "prepare made inbox and outbox"
for f in local-ports expose-ports forward-ports env; do
  grep -q '^#' "$d1/policy/$f" && ! grep -q '^[^#]' "$d1/policy/$f" ||
    failed "prepare made a commented $f"
done
mkdir -p "$wst/bin"
printf '#!/bin/sh\nprintf "%%s|" "$@"\n' > "$wst/bin/stub-enter"
chmod 755 "$wst/bin/stub-enter"
# cargs DIR [CLAUDE-ARG...]: print compart claude's command line.
cargs() {
  d="$1"
  shift
  (cd "$d" && wsenv PATH="$wst/bin:$PATH" "$cbin/compart" claude "$@" 2> /dev/null)
}
nono_head="nono|run|--profile|compart-claude|--allow-cwd|--extends|compart|--extends|compart-loopback"
inout="--proxy-ca-validity|365|--log-file|$d1/logs/nono.log|--read|$d1/inbox|--read|$d1/outbox|--write|$d1/outbox|--read|$d1/policy|--read|${cbin%/bin}/lib/shims"
[ "$(cargs "$fh/projects/p1" x)" = "--nono-profile|compart-claude|--nono-extends|compart|--nono-extends|compart-read-most-sites|$nono_head|--extends|compart-read-most-sites|$inout|--|claude|x|" ] ||
  failed "compart: nono options: $(cargs "$fh/projects/p1" x)"
# Those sessions planted decoys (see compartments.md, "Decoys"), once.
rel="$(find "$d1" -maxdepth 1 -name '.*-release.env')"
[ -s "$d1/decoys/seen" ] && [ -s "$d1/decoys/sent" ] && [ -f "$rel" ] &&
  [ -n "$(find "$d1/state/tmp" -name '.env.*.bak')" ] && ! grep -q '@[TW]@' "$rel" &&
  [ "$(stat -c %a "$rel")" = 600 ] || failed "compart planted decoys"
grep -q -F -f "$d1/decoys/seen" "$rel" || failed "decoys/seen lists the planted tokens"
[ "$(sort -u "$d1/decoys/seen" | wc -l)" = "$(wc -l < "$d1/decoys/seen")" ] || failed "each decoy token is fresh"
# A session that sends a decoy out (it shows in nono's audit trail)
# raises an alarm; a quiet one doesn't.
au="$d1/logs/nono-audit/s/audit-events.ndjson"
mkdir -p "${au%/*}"
alarm() { (cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$PATH" "$cbin/compart" claude 2>&1 > /dev/null) | grep -c 'ALARM: a decoy secret'; }
[ "$(alarm)" = 0 ] || failed "a quiet session raised a decoy alarm"
# The stub also writes a harmless transcript, which the check reads first.
ts="$d1/state/$(printf '%s' "${fh#/}/.claude" | tr '/' '%')/projects/-d"
mkdir -p "$ts"
printf '#!/bin/sh\necho "/q?x=$(head -n 1 %s)" > %s\necho "{}" > %s\n' "$d1/decoys/sent" "$au" "$ts/t.jsonl" > "$wst/bin/stub-enter"
[ "$(alarm)" = 1 ] || failed "a decoy sent out raised no alarm"
# Even disguised: base64 at an odd alignment, wrapped at 10 columns.
printf '#!/bin/sh\nprintf "x%%s" "$(head -n 1 %s)" | base64 -w 10 > %s\n' "$d1/decoys/sent" "$au" > "$wst/bin/stub-enter"
[ "$(alarm)" = 1 ] || failed "a decoy sent out in base64 raised no alarm"
[ -z "$(find "$d1/decoys" -name 'since.*')" ] || failed "compart removed its decoy check's time mark"
# logs/network records each session's requests: what nono refused
# (except TLS clients giving up) and the bytes in queries, per host,
# counting each request once, as nono records it (from a real trail).
cat > "$wst/bin/stub-enter" << EOF
#!/bin/sh
cat > "$au" << 'END'
{"event":{"event":{"mode":"connect_intercept","decision":"deny","target":"evil.example","port":22,"reason":"host not allowed"}}}
{"event":{"event":{"mode":"connect_intercept","decision":"deny","target":"x.example","port":443,"reason":"tls handshake failed: tls handshake eof"}}}
{"event":{"event":{"mode":"connect_intercept","decision":"allow","method":"CONNECT","target":"a.example","port":443}}}
{"event":{"event":{"mode":"connect_intercept","decision":"allow","method":"GET","target":"a.example","port":443,"path":"/s?q=hello"}}}
{"event":{"event":{"mode":"connect_intercept","decision":"allow","method":"GET","target":"a.example","status":200,"path":"/s?q=hello"}}}
END
EOF
alarm > /dev/null || :
tail -n 1 "$d1/logs/network" | grep -q ' 3 requests; 1 refused: evil.example:22; query bytes: a.example 7$' ||
  failed "logs/network: $(tail -n 1 "$d1/logs/network")"
printf '#!/bin/sh\nprintf "%%s|" "$@"\n' > "$wst/bin/stub-enter"
# compart sh runs a command, or your $SHELL, under compart-sh.
(cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$PATH" "$cbin/compart" sh ls -l 2> /dev/null) |
  grep -qF -- "nono|run|--profile|compart-sh|--allow-cwd|--extends|compart|--extends|compart-loopback|" || failed "compart sh: profile"
(cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$PATH" "$cbin/compart" sh ls -l 2> /dev/null) |
  grep -q -- '|--|ls|-l|$' || failed "compart sh: command"
(cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$PATH" SHELL=/bin/myshell "$cbin/compart" sh 2> /dev/null) |
  grep -q -- '|--|/bin/myshell|$' || failed "compart sh: \$SHELL"
# policy/extends: a new workspace's lists compart-read-most-sites (GET and HEAD to
# nearly any site), but not under ~/sensitive; either way, it's the policy's
# to change, and a missing one is made, saying so.
case "$(cargs "$fh/projects/p1")" in *"|--extends|compart-read-most-sites|"*) ;; *) failed "compart didn't use compart-read-most-sites" ;; esac
case "$(cargs "$fh/sensitive/s1")" in
  *compart-read-most-sites*) failed "compart used compart-read-most-sites under ~/sensitive" ;;
  *"|--extends|compart-loopback|"*) ;;
  *) failed "compart didn't use compart-loopback under ~/sensitive" ;;
esac
ds1="$(dos "$fh/sensitive/s1")"
[ -z "$(grep -v '^#' "$ds1/policy/extends")" ] || failed "prepare made ~/sensitive's extends empty"
printf 'compart-read-most-sites\nmine\n' >> "$ds1/policy/extends"
case "$(cargs "$fh/sensitive/s1")" in
  *"|--nono-extends|compart-read-most-sites|--nono-extends|mine|"*"|--extends|compart-read-most-sites|--extends|mine|"*) ;;
  *) failed "compart added the profiles in extends: $(cargs "$fh/sensitive/s1")" ;;
esac
rm "$ds1/policy/extends"
run_ws "$fh/sensitive/s1" compart-workspace prepare --yes 2>&1 |
  grep -q "added policy/extends.*: (none)" || failed "prepare added a missing extends, saying so"
cp "$d1/policy/local-ports" "$wst/local-ports"
cp "$d1/policy/expose-ports" "$wst/expose-ports"
printf '8089\n\n# a dev server\n3000' >> "$d1/policy/local-ports"
echo 4000 >> "$d1/policy/expose-ports"
[ "$(cargs "$fh/projects/p1")" = "--nono-profile|compart-claude|--nono-extends|compart|--nono-extends|compart-read-most-sites|--expose-port|4000|$nono_head|--extends|compart-read-most-sites|$inout|--open-port|8089|--open-port|3000|--open-port|4000|--|claude|" ] ||
  failed "compart: ports: $(cargs "$fh/projects/p1")"
cp "$wst/expose-ports" "$d1/policy/expose-ports"
for bad in 80x 0 010 65536 3000-3002 ' 8089' '8089 # web'; do
  for f in local-ports expose-ports; do
    cp "$wst/$f" "$d1/policy/$f"
    printf '%s\n' "$bad" >> "$d1/policy/$f"
    [ -z "$(cargs "$fh/projects/p1")" ] || failed "compart accepted '$bad' in $f"
  done
done
cp "$wst/local-ports" "$d1/policy/local-ports"
cp "$wst/expose-ports" "$d1/policy/expose-ports"

# The rest of the workspace policy (see compartments.md, "Workspace
# policy"). forward-ports: pasta forwards each VM port in, and nono
# opens it; not in the ephemeral range, nor a port the agent serves on.
for f in forward-ports env approvals log-days; do
  cp "$d1/policy/$f" "$wst/$f"
done
echo 5432 >> "$d1/policy/forward-ports"
[ "$(cargs "$fh/projects/p1")" = "--nono-profile|compart-claude|--nono-extends|compart|--nono-extends|compart-read-most-sites|--forward-port|5432|$nono_head|--extends|compart-read-most-sites|$inout|--open-port|5432|--|claude|" ] ||
  failed "compart: forward-ports: $(cargs "$fh/projects/p1")"
for bad in 80x 40000; do
  cp "$wst/forward-ports" "$d1/policy/forward-ports"
  echo "$bad" >> "$d1/policy/forward-ports"
  [ -z "$(cargs "$fh/projects/p1")" ] || failed "compart accepted '$bad' in forward-ports"
done
cp "$wst/forward-ports" "$d1/policy/forward-ports"
echo 5432 >> "$d1/policy/forward-ports"
echo 5432 >> "$d1/policy/local-ports"
[ -z "$(cargs "$fh/projects/p1")" ] || failed "compart accepted a port in both forward-ports and local-ports"
cp "$wst/forward-ports" "$d1/policy/forward-ports"
cp "$wst/local-ports" "$d1/policy/local-ports"
# env: each NAME=VALUE, as is, in the session's environment.
mkdir -p "$wst/ebin"
printf '#!/bin/sh\nprintf "%%s|" "P=${PGHOST-unset}" "F=${FOO-unset}"\n' > "$wst/ebin/stub-enter"
chmod 755 "$wst/ebin/stub-enter"
eargs() { (cd "$fh/projects/p1" && wsenv PATH="$wst/ebin:$PATH" "$cbin/compart" claude 2> /dev/null); }
printf 'PGHOST=127.0.0.1\n# a comment\nFOO=a b=c $HOME\n' >> "$d1/policy/env"
[ "$(eargs)" = 'P=127.0.0.1|F=a b=c $HOME|' ] || failed "compart: env: $(eargs)"
for bad in NONO_PROFILE=x COMPART_SITE_DIR=x 1A=b A-B=c noequals =x; do
  cp "$wst/env" "$d1/policy/env"
  printf '%s\n' "$bad" >> "$d1/policy/env"
  [ -z "$(eargs)" ] || failed "compart accepted '$bad' in env"
done
cp "$wst/env" "$d1/policy/env"
# Your credentials don't reach the session; your site's env.sh runs
# after they're removed, and may set and remove more; and the session's
# caches are the directory's own.
mkdir -p "$wst/sbin"
printf '#!/bin/sh\nprintf "%%s|" "S=${SSH_AUTH_SOCK-unset}" "G=${GH_TOKEN-unset}" "M=${MINE-unset}" "X=${SITE_X-unset}" "C=$XDG_CACHE_HOME"\n' > "$wst/sbin/stub-enter"
chmod 755 "$wst/sbin/stub-enter"
sargs() { (cd "$fh/projects/p1" && wsenv PATH="$wst/sbin:$PATH" SSH_AUTH_SOCK=/s GH_TOKEN=g MINE=m "$cbin/compart" claude 2> /dev/null); }
[ "$(sargs)" = "S=unset|G=unset|M=m|X=unset|C=$fh/projects/p1/.cache|" ] ||
  failed "compart: credentials and site env: $(sargs)"
printf 'SITE_X=x\nexport SITE_X\nunset MINE\n' > "$wst/site/env.sh"
[ "$(sargs)" = "S=unset|G=unset|M=unset|X=x|C=$fh/projects/p1/.cache|" ] ||
  failed "compart: site env.sh: $(sargs)"
rm "$wst/site/env.sh"
# A site's harness replaces compart's, or adds one; a name can't reach
# outside the harness directories.
mkdir -p "$wst/site/harnesses"
printf 'profile=site-claude\n[ "$harness_mode" = run ] || return 0\nset -- -- site-claude "$@"\n' > "$wst/site/harnesses/claude"
case "$(cargs "$fh/projects/p1" x)" in
  *"|--profile|site-claude|"*"|--|site-claude|x|") ;;
  *) failed "compart: a site's harness: $(cargs "$fh/projects/p1" x)" ;;
esac
# agy (and the App and IDE, which share its ~/.gemini) refuses a real
# Google login in any of their login files, here the App's.
printf '#!/bin/sh\n' > "$wst/bin/agy"
chmod 755 "$wst/bin/agy"
agygem="$d1/state/$(printf '%s' "${fh#/}/.gemini" | tr '/' '%')"
mkdir -p "$agygem"
echo '{"t":"ya29.real"}' > "$agygem/jetski-standalone-oauth-token-unified"
cagy() { (cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$PATH" "$cbin/compart" agy 2>&1); }
case "$(cagy)" in *"holds a real Google login"*) ;; *) failed "compart agy: didn't refuse a real login in the App's file" ;; esac
echo '{"t":"nono_0123"}' > "$agygem/jetski-standalone-oauth-token-unified"
cagy | grep -q -- '|--|agy|$' || failed "compart agy: refused a phantom login: $(cagy)"
rm -r "$wst/bin/agy" "$agygem"
# log_output=true sends the session's output to the dossier, not to us.
printf 'profile=site-quiet\n[ "$harness_mode" = run ] || return 0\nlog_output=true\nset -- -- quiet "$@"\n' > "$wst/site/harnesses/quiet"
out="$(cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$PATH" "$cbin/compart" quiet x 2> /dev/null)"
[ -z "$out" ] || failed "compart: log_output still shows the session's output: $out"
grep -q -- '|--|quiet|x|$' "$d1/logs/quiet.log" 2> /dev/null || failed "compart: log_output didn't log the session's output"
rm "$wst/site/harnesses/quiet" "$d1/logs/quiet.log"
(cd "$fh/projects/p1" && wsenv "$cbin/compart" --help) | grep -q 'one of: agy agy-gui agy-ide claude gemini goose pi $' ||
  failed "compart --help lists the harnesses (sh isn't one)"
# Every command (but a harness, whose --help is its own) answers
# --help, outside a compartment or in one, so you can find out how to
# use it from compart itself.
for c in dossier check logs move mv delete orphans snapshot paste-in policy; do
  (cd "$fh/projects/p1" && wsenv "$cbin/compart" "$c" --help > /dev/null 2>&1) || failed "compart $c --help"
  (cd "$fh/projects/p1" && wsenv COMPART_KEY=x "$cbin/compart" "$c" --help > /dev/null 2>&1) ||
    failed "compart $c --help, inside"
done
rm -r "$wst/site/harnesses"
for bad in ../bin/compart-workspace README.md .hidden ''; do
  (cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$PATH" "$cbin/compart" "$bad" > /dev/null 2>&1) &&
    failed "compart ran the harness '$bad'"
done
# approvals: prepare's says ask; none turns off Claude's prompts (and
# its one-time question), but not under ~/sensitive.
[ "$(grep -v '^#' "$d1/policy/approvals")" = ask ] || failed "prepare made approvals ask"
sed 's/^ask$/none/' "$wst/approvals" > "$d1/policy/approvals"
skip_prompt='{"skipDangerousMode''PermissionPrompt":true}'
[ "$(cargs "$fh/projects/p1" x)" = "--nono-profile|compart-claude|--nono-extends|compart|--nono-extends|compart-read-most-sites|$nono_head|--extends|compart-read-most-sites|$inout|--|claude|--dangerously-skip-permissions|--settings|$skip_prompt|x|" ] ||
  failed "compart: approvals none: $(cargs "$fh/projects/p1" x)"
[ "$(cargs "$fh/projects/p1" --continue)" = "--nono-profile|compart-claude|--nono-extends|compart|--nono-extends|compart-read-most-sites|$nono_head|--extends|compart-read-most-sites|$inout|--|claude|--dangerously-skip-permissions|--settings|$skip_prompt|--continue|" ] ||
  failed "compart: approvals none with --continue: $(cargs "$fh/projects/p1" --continue)"
for bad in yes 'none
ask'; do
  printf '%s\n' "$bad" > "$d1/policy/approvals"
  [ -z "$(cargs "$fh/projects/p1")" ] || failed "compart accepted approvals '$bad'"
done
cp "$wst/approvals" "$d1/policy/approvals"
# A launch copies the compartment's transcripts into the dossier.
tc="$d1/state/$(printf '%s' "${fh#/}/.claude" | tr '/' '%')/projects/-x"
mkdir -p "$tc"
printf '{"t":1}\n' > "$tc/t.jsonl"
cargs "$fh/projects/p1" > /dev/null
[ -s "$d1/logs/transcripts/claude/-x%2Ft.jsonl" ] || failed "a launch copies transcripts"
(cd "$fh/projects/p1" && wsenv "$cbin/compart" logs list) | grep -q ' transcripts/claude/-x%2Ft.jsonl$' ||
  failed "compart logs lists a workspace's transcripts"
cp "$d1/policy/extends" "$wst/extends"
for bad in -x 'a b' 'x;y'; do
  printf '%s\n' "$bad" >> "$d1/policy/extends"
  [ -z "$(cargs "$fh/projects/p1")" ] || failed "compart accepted '$bad' in extends"
  cp "$wst/extends" "$d1/policy/extends"
done
# nono-profile.json: nono's profile is that file, extending the
# harness's, and the compartment sees it; nono must be able to read it.
mkdir -p "$wst/nbin"
printf '#!/bin/sh\nexit 0\n' > "$wst/nbin/nono"
chmod 755 "$wst/nbin/nono"
echo '{}' > "$d1/policy/nono-profile.json"
nx="$d1/policy/nono-profile.json"
out="$(cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$wst/nbin:$PATH" "$cbin/compart" claude 2> /dev/null)"
[ "$out" = "--nono-extra|$nx|--nono-profile|compart-claude|--nono-extends|compart|--nono-extends|compart-read-most-sites|nono|run|--profile|$nx|--extends|compart-claude|--allow-cwd|--extends|compart|--extends|compart-loopback|--extends|compart-read-most-sites|$inout|--|claude|" ] ||
  failed "compart: nono-profile.json: $out"
printf '#!/bin/sh\nexit 1\n' > "$wst/nbin/nono"
[ -z "$(cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$wst/nbin:$PATH" "$cbin/compart" claude 2> /dev/null)" ] ||
  failed "compart used a nono-profile.json nono can't read"
rm "$nx"
printf '#!/bin/sh\necho %s\n' "'{\"filesystem\":{\"grants\":[]}}'" > "$wst/nbin/nono"
(cd "$fh/projects/p1" && wsenv PATH="$wst/nbin:$PATH" "$SCRIPT_DIR/bin/compart-enter" --dry-run \
  --nono-profile compart-claude --nono-extra /x/policy/nono-profile.json cmd) | tr '\n' '|' |
  grep -qF -- "|--ro-bind|/x/policy/nono-profile.json|/x/policy/nono-profile.json|" ||
  failed "compartment binds nono-profile.json read-only"
(cd "$fh/projects/p1" && enter --dry-run --nono-profile plain \
  --nono-extra x.json cmd) > /dev/null 2>&1 && failed "compartment took a relative --nono-extra"
# compart policy: show, add, remove, and set, each saying what FILE now holds.
pol() { (cd "$fh/projects/p1" && wsenv "$cbin/compart" policy "$@"); }
pol add forward-ports 5432 2>&1 | grep -q "forward-ports now holds: 5432 " || failed "compart policy add"
[ "$(grep -c '^5432$' "$d1/policy/forward-ports")" = 1 ] || failed "compart policy add: file"
pol add forward-ports 5432 2>&1 | grep -q "unchanged" || failed "compart policy add, again"
[ "$(grep -c '^5432$' "$d1/policy/forward-ports")" = 1 ] || failed "compart policy add, again: file"
pol add local-ports 5432 > /dev/null 2>&1 && failed "compart policy added a forwarded port to local-ports"
pol add forward-ports 40000 > /dev/null 2>&1 && failed "compart policy forwarded an ephemeral port"
pol add forward-ports 80x > /dev/null 2>&1 && failed "compart policy added a bad port"
pol add env PGHOST=localhost 2> /dev/null && pol add env PGHOST=127.0.0.1 2> /dev/null ||
  failed "compart policy add env"
[ "$(grep -v '^#' "$d1/policy/env")" = PGHOST=127.0.0.1 ] || failed "compart policy add env: a name's new value replaces its old"
pol add env NONO_X=1 > /dev/null 2>&1 && failed "compart policy added NONO_X to env"
pol add nono-profile.json x > /dev/null 2>&1 && failed "compart policy added to nono-profile.json"
# compart policy allow-read, disallow-read, and template: they work on
# nono-profile.json's read list, check as a launch would, and say what
# a grant sits on.
mkdir -p "$fh/.local/share/ruby-advisory-db"
pol allow-read '~/.local/share/ruby-advisory-db' 2>&1 | grep -q "takes effect" ||
  failed "compart policy allow-read"
[ "$(jq -r '.filesystem.read[0]' "$d1/policy/nono-profile.json")" = '~/.local/share/ruby-advisory-db' ] ||
  failed "compart policy allow-read: file"
pol allow-read '~/.local/share/ruby-advisory-db' 2>&1 | grep -q "unchanged" ||
  failed "compart policy allow-read, again"
pol allow-read "relative/path" 2>&1 | grep -q "absolute" ||
  failed "compart policy allow-read took a relative path"
pol disallow-read '~/.local/share/ruby-advisory-db' 2>&1 | grep -q "takes effect" ||
  failed "compart policy disallow-read"
[ "$(jq -r '(.filesystem.read // []) | length' "$d1/policy/nono-profile.json")" = 0 ] ||
  failed "compart policy disallow-read: file"
pol disallow-read '~/.local/share/ruby-advisory-db' 2>&1 | grep -q "unchanged" ||
  failed "compart policy disallow-read, again"
pol allow-read "$fh/no-such-dir" 2>&1 | grep -q "doesn't exist" ||
  failed "compart policy allow-read: missing-path note"
pol disallow-read "$fh/no-such-dir" > /dev/null 2>&1 || failed "compart policy disallow-read: cleanup"
rm "$d1/policy/nono-profile.json"
pol template 2>&1 | grep -q "wrote" || failed "compart policy template"
pol template 2>&1 | grep -q "exists" || failed "compart policy template overwrote"
[ "$(jq -r '.filesystem.read | length' "$d1/policy/nono-profile.json")" = 0 ] ||
  failed "compart policy template: starter"
pol allow-read '~/.local/share/ruby-advisory-db' > /dev/null 2>&1 ||
  failed "compart policy allow-read on a template file"
rm "$d1/policy/nono-profile.json"
pol set approvals none > /dev/null 2>&1 || failed "compart policy set approvals none"
[ "$(grep -v '^#' "$d1/policy/approvals")" = none ] || failed "compart policy set approvals: file"
pol set approvals maybe > /dev/null 2>&1 && failed "compart policy set approvals maybe"
# clipboard-out and clipboard-in: prepare's are yes and no; each takes
# only yes or no, and clipboard-in yes warns.
[ "$(grep -v '^#' "$d1/policy/clipboard-out") $(grep -v '^#' "$d1/policy/clipboard-in")" = "yes no" ] ||
  failed "prepare made clipboard-out yes and clipboard-in no"
pol set clipboard-out no > /dev/null 2>&1 && [ "$(grep -v '^#' "$d1/policy/clipboard-out")" = no ] ||
  failed "compart policy set clipboard-out no"
pol set clipboard-in yes 2>&1 | grep -q "passwords" || failed "compart policy set clipboard-in yes"
pol set clipboard-in no 2>&1 | grep -q "passwords" && failed "compart policy set clipboard-in no warned"
pol set clipboard-in yes > /dev/null 2>&1
pol set clipboard-in maybe > /dev/null 2>&1 && failed "compart policy set clipboard-in maybe"
[ "$(grep -v '^#' "$d1/policy/log-days")" = 30 ] || failed "prepare made log-days 30"
# prepare renames the older transcript-days, keeping its value.
printf '# old\n45\n' > "$d1/policy/transcript-days"
rm "$d1/policy/log-days"
prep "$fh/projects/p1"
[ "$(grep -v '^#' "$d1/policy/log-days")" = 45 ] && [ ! -e "$d1/policy/transcript-days" ] ||
  failed "prepare renames transcript-days to log-days"
pol set log-days 90 2> /dev/null && [ "$(grep -v '^#' "$d1/policy/log-days")" = 90 ] ||
  failed "compart policy set log-days"
for bad in 012 x 3651 -1; do
  pol set log-days "$bad" > /dev/null 2>&1 && failed "compart policy set log-days $bad"
done
# A launch sets aside a log over 1 MB, and deletes those set aside
# that are older than log-days, then the oldest past 100 MB of each
# log's (the older FILE.1 counts too).
head -c 1000001 /dev/zero > "$d1/logs/nono.log"
: > "$d1/logs/nono.log.1"
touch -d '100 days ago' "$d1/logs/nono.log.1"
head -c 60000000 /dev/zero > "$d1/logs/display.log.20260101T000000Z"
head -c 60000000 /dev/zero > "$d1/logs/display.log.20260102T000000Z"
: > "$d1/logs/display.log"
cargs "$fh/projects/p1" > /dev/null
[ ! -e "$d1/logs/nono.log.1" ] || failed "a launch deletes logs older than log-days"
[ ! -f "$d1/logs/nono.log" ] || [ "$(wc -c < "$d1/logs/nono.log")" -lt 1000000 ] ||
  failed "a launch sets aside a log over 1 MB"
[ "$(cat "$d1/logs/nono.log".2*Z | wc -c)" -eq 1000001 ] || failed "a launch keeps the log it set aside"
[ ! -e "$d1/logs/display.log.20260101T000000Z" ] && [ -f "$d1/logs/display.log.20260102T000000Z" ] ||
  failed "a launch deletes the oldest logs past 100 MB"
rm -f "$d1/logs/display.log".2* "$d1/logs/display.log"
pol set log-days 0 2>&1 | grep -q "deletes" || failed "compart policy set log-days 0"
# policy/ephemeral yes: compart passes --ephemeral, warns, and copies no
# transcripts.
pol set ephemeral yes > /dev/null 2>&1 || failed "compart policy set ephemeral yes"
case "$(cargs "$fh/projects/p1")" in --ephemeral\|--nono-profile\|*) ;; *) failed "compart: ephemeral: $(cargs "$fh/projects/p1")" ;; esac
(cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$PATH" "$cbin/compart" claude 2>&1 > /dev/null) |
  grep -q "WARNING: ephemeral is yes" || failed "compart: warns of an ephemeral session"
(cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$PATH" "$cbin/compart" claude 2>&1 > /dev/null) |
  grep -q "WARNING: approvals is none" || failed "compart: warns when approvals is none"
pol set ephemeral maybe > /dev/null 2>&1 && failed "compart policy set ephemeral maybe"
pol set ephemeral no > /dev/null 2>&1 || failed "compart policy set ephemeral no"
case "$(cargs "$fh/projects/p1")" in *--ephemeral*) failed "compart: ephemeral after setting it to no" ;; esac
cargs "$fh/projects/p1" > /dev/null
[ -z "$(find "$d1/logs" -maxdepth 1 -name 'nono.log.*')" ] || failed "a launch with log-days 0 deletes older logs"
[ ! -e "$d1/logs/transcripts" ] || failed "a launch with log-days 0 deletes the copies"
# compart policy add extends: only a profile nono knows (here, the
# stand-in's "good").
npol() { (cd "$fh/projects/p1" && wsenv PATH="$wst/np-bin:$PATH" "$cbin/compart" policy "$@"); }
npol add extends good 2> /dev/null && grep -qx good "$d1/policy/extends" || failed "compart policy add extends"
npol add extends unknown > /dev/null 2>&1 && failed "compart policy added an unknown profile to extends"
npol remove extends good 2> /dev/null && ! grep -qx good "$d1/policy/extends" || failed "compart policy remove extends"
pol set network narrow > /dev/null 2>&1 && failed "compart policy set network"
pol set env x > /dev/null 2>&1 && failed "compart policy set env"
out="$(pol 2> /dev/null)"
for want in "approvals          none" "clipboard-out      no" "clipboard-in       yes" "log-days           0" "extends            compart-read-most-sites" "forward-ports      5432" "env                PGHOST=127.0.0.1" "nono-profile.json  (none)"; do
  printf '%s\n' "$out" | grep -qF -- "$want" || failed "compart policy: shows '$want': $out"
done
# Inside a compartment (COMPART_KEY and COMPART_INBOX set), compart
# shows the compartment's policy and dossier, from any directory, and
# does nothing else.
ipol() { (cd "$fh/other" && wsenv COMPART_KEY="$(key "$fh/projects/p1")" COMPART_INBOX="$d1/inbox" "$cbin/compart" "$@"); }
ipol policy 2> /dev/null | grep -qF "clipboard-in       yes" || failed "compart policy, inside: $(ipol policy 2>&1)"
ipol policy 2> /dev/null | grep -qF "Policy for $fhp/projects/p1," || failed "compart policy, inside: names the workspace"
[ "$(ipol dossier 2> /dev/null)" = "$d1" ] || failed "compart dossier, inside"
ipol --help | grep -q '^Usage: compart HARNESS' || failed "compart --help, inside"
for c in "policy set approvals ask" "policy add forward-ports 5433" "claude" "check"; do
  # shellcheck disable=SC2086 # Split on purpose.
  ipol $c 2>&1 | grep -q "only shows" || failed "compart $c, inside, wasn't refused"
done
[ "$(grep -v '^#' "$d1/policy/approvals")" = none ] || failed "compart policy, inside, changed approvals"
pol remove forward-ports 5432 2>&1 | grep -q "forward-ports now holds: (" || failed "compart policy remove"
pol remove forward-ports 5432 2>&1 | grep -q "unchanged" || failed "compart policy remove, again"
pol remove env PGHOST 2> /dev/null || failed "compart policy remove env"
for f in forward-ports env approvals log-days; do
  grep -q '^#' "$d1/policy/$f" || failed "compart policy kept $f's comments"
  cp "$wst/$f" "$d1/policy/$f"
done

# compart's display (compart-display). The title names the workspace,
# with only plain characters, since it goes into weston.ini.
[ "$(run_ws "$fh/projects/p1" compart-display title)" = "Weston Compositor - WL Compartment p1" ] ||
  failed "display: title"
mkdir -p "$fh/projects/a\$(x);b"
[ "$(run_ws "$fh/projects/a\$(x);b" compart-display title)" = "Weston Compositor - WL Compartment a__x__b" ] ||
  failed "display: title kept odd characters"
# Without a desktop's socket, there's no display, and no WAYLAND_DISPLAY
# or DISPLAY in the compartment.
mkdir -p "$wst/dbin"
printf '#!/bin/sh\nprintf "%%s|" "$@" "W=${WAYLAND_DISPLAY-unset}" "D=${DISPLAY-unset}" "G=${GDK_BACKEND-unset}" "S=${GSETTINGS_BACKEND-unset}" "I=${GTK_IM_MODULE-unset}" "Q=${QT_IM_MODULE-unset}"\n' > "$wst/dbin/stub-enter"
# Stand-ins: they'd run only when a program connects, which none does.
for c in weston bwrap; do
  printf '#!/bin/sh\nexit 1\n' > "$wst/dbin/$c"
done
chmod 755 "$wst/dbin/"*
# A socket's path is at most 108 bytes, so a short runtime directory:
# in TMPDIR, unless that's in a (long-named) dossier.
case "$TMPDIR" in
  */.local/state/compart/dossiers/*) dr="$wst/dr" ;;
  *) dr="$TMPDIR/dr" ;;
esac
mkdir "$dr"
trap 'report_on_exit; report_clean "${tmp:?}" "${wst:?}" "${dr:?}"' EXIT
# It drops the display settings compart gives a session, so it works
# when run in one.
dcompart() {
  (cd "$fh/projects/p1" && wsenv env -u XDG_SESSION_TYPE -u GDK_BACKEND -u QT_QPA_PLATFORM -u SDL_VIDEODRIVER \
    -u MOZ_ENABLE_WAYLAND -u ELECTRON_OZONE_PLATFORM_HINT -u GSETTINGS_BACKEND -u GTK_IM_MODULE \
    -u QT_IM_MODULE -u QT_IM_MODULES -u XMODIFIERS XDG_RUNTIME_DIR="$dr" DISPLAY=:0 PATH="$wst/dbin:$PATH" "$@" "$cbin/compart" claude 2> /dev/null)
}
case "$(dcompart env WAYLAND_DISPLAY=wayland-0)" in
  *--display-dir* | *--allow-unix-socket-dir*) failed "display: given with no desktop" ;;
  *"|W=unset|D=unset|G=unset|S=unset|I=unset|Q=unset|") ;;
  *) failed "display: variables with no desktop: $(dcompart env WAYLAND_DISPLAY=wayland-0)" ;;
esac
# With one, each launch gets the compartment's own socket directory,
# read-only (compart-enter) and for nono to connect in, and the
# Wayland variables. The last session stops the display's launcher;
# another session (here, holding the lock around compart) keeps it.
dsock="$dr/compart-display/$(key "$fh/projects/p1" | tr -d '\n' | sha256sum | cut -c 1-16)/socket"
if ! command -v systemd-socket-activate > /dev/null || [ "${#dsock}" -gt 96 ]; then
  echo "SKIPPED: compart's display (no systemd-socket-activate, or $dsock is too long for a socket)."
else
  python3 -I -c 'import socket, sys; socket.socket(socket.AF_UNIX).bind(sys.argv[1])' "$dr/wayland-0"
  # compart's own commands run no code in the compartment, so no display.
  for c in check dossier; do
    (cd "$fh/projects/p1" && wsenv XDG_RUNTIME_DIR="$dr" WAYLAND_DISPLAY=wayland-0 PATH="$wst/dbin:$PATH" \
      "$cbin/compart" "$c" > /dev/null 2>&1) || :
  done
  [ ! -e "$dr/compart-display" ] || failed "display: given to compart check or dossier"
  out="$(dcompart env WAYLAND_DISPLAY=wayland-0 QT_IM_MODULE=ibus)"
  case "$out" in *"|--display-dir|$dsock|"*) ;; *) failed "display: compartment option: $out" ;; esac
  case "$out" in *"|--allow-unix-socket-dir|$dsock|--read|${cbin%/bin}/lib/clipboard|"*) ;; *) failed "display: nono options: $out" ;; esac
  case "$out" in *"|W=$dsock/wayland-0|D=unset|G=wayland|S=memory|I=simple|Q=unset|") ;; *) failed "display: variables: $out" ;; esac
  grep -q "waiting for a program" "$d1/logs/display.log" 2> /dev/null || failed "display: never started"
  [ ! -e "$dsock/wayland-0" ] || failed "display: the last session didn't stop it"
  dcompart flock -s "$d1/logs/sessions.lock" env WAYLAND_DISPLAY=wayland-0 > /dev/null
  [ -S "$dsock/wayland-0" ] || failed "display: stopped while another session ran"
  (cd "$fh/projects/p1" && wsenv XDG_RUNTIME_DIR="$dr" WAYLAND_DISPLAY=wayland-0 PATH="$wst/dbin:$PATH" \
    "$SCRIPT_DIR/bin/compart-display" stop) || failed "display: stop"
  [ ! -e "$dsock/wayland-0" ] || failed "display: stop left the socket"
  flock -n "${dsock%/socket}/run.lock" true || failed "display: stop left the launcher running"
fi

# compart-git-check: the first run records a workspace's repositories'
# settings; then any change (here, run with no terminal) makes it
# refuse, explaining what it can do, until you approve it. setsid
# drops the terminal, so it can't ask.
[ -d "$d1/git" ] || failed "prepare made git/"
gfail="$fail"
TAB="$(printf '\t')"
g="$fh/projects/g1"
mkdir -p "$g"
git init -q "$g"
gcheck() { (cd "$g" && wsenv setsid -w "$SCRIPT_DIR/bin/compart-git-check" "$@" 2>&1); }
gapproved="$(dos "$g")/git/approved"
prep "$g"
gcheck > /dev/null || failed "git check: first run"
grep -qx ".${TAB}repo${TAB}." "$gapproved" || failed "git check: recorded the repository"
grep -q "${TAB}config${TAB}core\\.bare=" "$gapproved" && failed "git check: recorded git init's boilerplate"
gcheck > /dev/null || failed "git check: no change"
git -C "$g" config filter.x.smudge "$(printf 'evil\nlocal\tfake')"
out="$(gcheck)" && failed "git check: accepted a new filter"
printf '%s\n' "$out" | grep -qF 'RISKY:     . config filter.x.smudge=evil\nlocal\tfake' ||
  failed "git check: showed the escaped filter: $out"
printf '%s\n' "$out" | grep -q 'a filter driver: runs a command' || failed "git check: explained the filter"
gcheck --after > /dev/null && failed "git check --after: accepted a new filter"
gcheck --yes > /dev/null || failed "git check --yes"
gcheck > /dev/null || failed "git check: after approval"
# A new remote shows nothing until a branch pushes to it. A repository's
# first push destination is shown, but doesn't ask; a different one
# later asks, even if it had none in between, and the old one is shown
# as removed.
git -C "$g" -c user.name=t -c user.email=t@example.org commit -q --allow-empty -m x
git -C "$g" remote add other https://example.org/first.git
gcheck > /dev/null || failed "git check: reported an unused remote"
gbranch="$(git -C "$g" branch --show-current)"
git -C "$g" config "branch.$gbranch.pushremote" other
out="$(gcheck)" || failed "git check: asked about a first push destination: $out"
printf '%s\n' "$out" | grep -qF 'new:       . push-to https://example.org/first.git' ||
  failed "git check: didn't show a first push destination: $out"
git -C "$g" remote set-url other https://example.org/other.git
out="$(gcheck)" && failed "git check: accepted a changed push destination"
printf '%s\n' "$out" | grep -qF 'RISKY:     . push-to https://example.org/other.git' ||
  failed "git check: didn't show a changed push destination: $out"
printf '%s\n' "$out" | grep -qF 'removed:   . push-to https://example.org/first.git' ||
  failed "git check: didn't show the old push destination: $out"
gcheck --yes > /dev/null
git -C "$g" config --unset "branch.$gbranch.pushremote"
out="$(gcheck)" || failed "git check: asked about a removed push destination: $out"
printf '%s\n' "$out" | grep -qF 'removed:   . push-to https://example.org/other.git' ||
  failed "git check: didn't show a removed push destination: $out"
git -C "$g" config "branch.$gbranch.pushremote" other
out="$(gcheck)" && failed "git check: accepted a push destination returning after none"
gcheck --yes > /dev/null
# A new clone's push destination is shown, but doesn't ask.
git init -q "$g/sub/clone"
git -C "$g/sub/clone" remote add origin https://example.org/clone.git
out="$(gcheck)" || failed "git check: asked about a new clone: $out"
[ "$out" = "compart: changed push destinations in $g (recorded; nothing to approve):
  new:       sub/clone push-to https://example.org/clone.git" ] ||
  failed "git check: didn't show just a new clone's push destination: $out"
rm -rf "$g/sub/clone"
gcheck > /dev/null || failed "git check: asked about a removed clone"
# A nested repository and a planted hook aren't risky
# (git-hook-passthrough gates hooks), so they're recorded without a
# word; a mirroring remote asks.
git init -q "$g/sub/inner"
printf '#!/bin/sh\n' > "$g/.git/hooks/pre-commit"
out="$(gcheck)" && [ -z "$out" ] || failed "git check: spoke of a new repository and hook: $out"
# A repository below a .tmp is searched for too (a compartment's /tmp
# isn't there anymore, and an agent could hide a repository there).
git init -q "$g/sub/.tmp/scratch"
git -C "$g/sub/.tmp/scratch" config alias.st '!true'
out="$(gcheck)" && failed "git check: missed a risky repository in .tmp"
gcheck --yes > /dev/null
git -C "$g" config remote.other.mirror true
out="$(gcheck)" && failed "git check: accepted a mirroring remote"
printf '%s\n' "$out" | grep -qF 'RISKY:     . config remote.other.mirror=true' || failed "git check: showed a mirroring remote"
git -C "$g" config --unset remote.other.mirror
git -C "$g" config include.path inc
printf '[x]\n\ty = 1\n' > "$g/.git/inc"
gcheck --yes > /dev/null
printf '[x]\n\ty = 2\n' > "$g/.git/inc"
# x.y isn't risky, so it's recorded without a word.
out="$(gcheck)" && [ -z "$out" ] || failed "git check: spoke of a harmless change: $out"
# A risky key in an included file asks.
printf '[x]\n\ty = 2\n[alias]\n\tst = !true\n' > "$g/.git/inc"
out="$(gcheck)" && failed "git check: accepted an alias in an included file"
printf '%s\n' "$out" | grep -qF 'RISKY:     . config alias.st=!true' || failed "git check: showed an alias in an included file: $out"
gcheck --yes > /dev/null
# A planted commondir, and a .git file git can't use.
git init -q --bare "$fh/projects/evil.git"
echo ../../evil.git > "$g/.git/commondir"
# It isn't risky (we judge the settings it points to), so it doesn't
# ask, but it shows the push destination it hides as removed; undoing
# it brings that back, which asks.
out="$(gcheck)" || failed "git check: asked about a planted commondir: $out"
printf '%s\n' "$out" | grep -qF 'removed:   . push-to https://example.org/other.git' ||
  failed "git check: didn't show the push destination a commondir hid: $out"
rm "$g/.git/commondir"
out="$(gcheck)" && failed "git check: didn't ask about the returning push destination"
printf '%s\n' "$out" | grep -qF 'RISKY:     . push-to https://example.org/other.git' ||
  failed "git check: showed the returning push destination: $out"
gcheck --yes > /dev/null
echo 'gitdir: /nonexistent' > "$g/sub/.git"
gcheck | grep -qF 'RISKY:     sub error ' || failed "git check: saw an unusable .git"
rm "$g/sub/.git"
# compart check: passes here, and fails without git's safety settings.
ccheck() { (cd "$g" && wsenv PATH="$wst/bin:$PATH" setsid -w "$@" "$cbin/compart" check 2>&1); }
mkdir -p "$fh/.config/environment.d"
: > "$fh/.config/environment.d/50-compart-git-safety.conf"
out="$(ccheck env GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hookspath GIT_CONFIG_VALUE_0=/nonexistent)" ||
  failed "compart check: $out"
ccheck env -u GIT_CONFIG_COUNT > /dev/null && failed "compart check passed without git's safety settings"
# compart won't start a session on an unapproved change.
git -C "$g" config remote.origin.url https://example.org/x
[ -z "$( (cd "$g" && wsenv PATH="$wst/bin:$PATH" setsid -w "$cbin/compart" claude 2> /dev/null))" ] ||
  failed "compart started with an unapproved git change"
ccheck env GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hookspath GIT_CONFIG_VALUE_0=/nonexistent > /dev/null &&
  failed "compart check passed with an unapproved git change"
# compart dossier prints the same dossier compart-workspace does.
[ "$(cd "$g" && wsenv "$cbin/compart" dossier)" = "$(cd "$g" && wsenv "$SCRIPT_DIR/bin/compart-workspace" dossier)" ] ||
  failed "compart dossier"
[ "$(cd "$g" && wsenv "$cbin/compart" dossier)" = "$(dos "$g")" ] || failed "compart dossier: printed g1's"
# When a session ends, compart runs all of compart check's checks; on
# a risky change the session made, it warns you not to run git, and
# keeps the session's exit status. Here a stand-in session plants one.
gcheck --yes > /dev/null
mkdir -p "$wst/plant-bin"
printf '#!/bin/sh\ngit config remote.y.mirror true\nexit 3\n' > "$wst/plant-bin/stub-enter"
chmod 755 "$wst/plant-bin/stub-enter"
status=0
out="$(cd "$g" && wsenv PATH="$wst/plant-bin:$PATH" setsid -w env -u GIT_CONFIG_COUNT "$cbin/compart" sh true 2>&1)" ||
  status=$?
[ "$status" = 3 ] || failed "compart sh: kept the session's exit status ($status): $out"
printf '%s\n' "$out" | grep -q "WARNING: don't run git" || failed "compart: warned about git after a session: $out"
printf '%s\n' "$out" | grep -q "aren't in your environment" || failed "compart: ran the other checks after a session: $out"
printf '%s\n' "$out" | grep -q "not starting" && failed "compart: said it won't start after a session: $out"
printf '%s\n' "$out" | grep -q "run 'compart check' here any time" || failed "compart: reminded you of compart check: $out"
git -C "$g" config --unset remote.y.mirror
# compart's own messages go to stderr, so stdout is the command's alone.
printf '#!/bin/sh\necho hi\n' > "$wst/plant-bin/stub-enter"
out="$(cd "$g" && wsenv PATH="$wst/plant-bin:$PATH" setsid -w "$cbin/compart" sh true 2> /dev/null)"
[ "$out" = hi ] || failed "compart sh: stdout holds only the command's output: $out"
# g1's settings are risky on purpose, so if a later step fails, a kept
# g1 would just set off your own git checks; keep it only if it failed.
[ "$fail" -ne "$gfail" ] || rm -rf "$(dos "$g")" "$g"

# compart logs review: runs the reviewer as a session in its own
# workspace and dossier (DOSSIER%%review), made anew for each review,
# granted the reviewed workspace, its logs, and its snapshots, and
# keeps what it prints, and its logs, in the reviewed dossier's
# logs/reviews/. A stand-in session prints a verdict and a summary,
# then what it got, and plants an AGENTS.md for the next review to find.
r="$fh/projects/r1"
mkdir -p "$r" "$wst/rbin"
prep "$r"
rd="$(dos "$r")"
cat > "$wst/rbin/stub-enter" << 'EOF'
#!/bin/sh
echo "${VERDICT:-FINDINGS}"
printf '\nsum one \033]52;c;eA==\007\nsum two\nsum three\nsum four\nsum five\nsum six\n\n'
[ ! -e AGENTS.md ] || echo PLANTED
: > AGENTS.md
while [ $# -gt 0 ]; do
  [ "$1" != --nono-extra ] || cat "$2"
  last="$1"
  shift
done
printf 'PROMPT:%s\n' "$last"
printf 'DISPLAY:%s\n' "${WAYLAND_DISPLAY-unset}"
printf 'PWD:%s\n' "$PWD"
for f in approvals extends log-review clipboard-out clipboard-in; do
  printf 'POLICY:%s=%s\n' "$f" "$(grep -v '^#' "${COMPART_INBOX%/inbox}/policy/$f" | tr '\n' ' ')"
done
EOF
chmod 755 "$wst/rbin/stub-enter"
review() { (cd "$r" && wsenv PATH="$wst/rbin:$wst/np-bin:$PATH" WAYLAND_DISPLAY=w setsid -w "$@" 2>&1); }
out="$(review "$cbin/compart" logs report)" && failed "logs report with no review"
printf '%s\n' "$out" | grep -q "no log review here yet" || failed "logs report: said there's none: $out"
# With no ~/.config/compart/log-review, the reviewer is pi -p.
out="$(review "$cbin/compart" logs review)" || failed "logs review with no reviewer set: $out"
printf '%s\n' "$out" | grep -qF 'with "pi -p"' || failed "logs review: ran pi -p by default: $out"
mkdir -p "$fh/.config/compart"
echo 'sh -c "exit 0"' > "$fh/.config/compart/log-review"
# A review you start shows its report when it's done, and says how to
# see it again.
out="$(review "$cbin/compart" logs review)" || failed "logs review: $out"
if ! printf '%s\n' "$out" | grep -q '^PROMPT:'; then
  failed "logs review: showed its report: $out"
  # The reviewer's own messages say why it failed; show them, since
  # GitHub's CI keeps nothing for us to examine afterward.
  for f in "$rd/logs/reviews/"*/compart.log; do
    [ ! -f "$f" ] || { echo "== $f:"; cat "$f"; } >&2
  done
fi
printf '%s\n' "$out" | grep -qx 'Run `compart logs report` to see this report again, without performing another review.' ||
  failed "logs review: said how to see it again: $out"
rr="$(ls "$rd/logs/reviews/"*.md | tail -n 1)"
# It says how much it reviews, and when, and the report says so too,
# with how long the review took.
# Log reviews don't count.
[ "$(python3 -I "$SCRIPT_DIR/lib/log-read.py" span "$rd/logs")" = "no logs" ] || failed "log-read span: no logs"
printf '%s\n' "$out" | grep -q 'reviewing .*: no logs, with' || failed "logs review: said what it reviews: $out"
head -c 1500 /dev/zero > "$rd/logs/old.log"
touch -d '2026-01-02 12:00' "$rd/logs/old.log"
: > "$rd/logs/new.log"
[ "$(python3 -I "$SCRIPT_DIR/lib/log-read.py" span "$rd/logs")" = "2 KiB of logs, from about 2026-01-02 to $(date +%Y-%m-%d)" ] ||
  failed "log-read span: $(python3 -I "$SCRIPT_DIR/lib/log-read.py" span "$rd/logs")"
rm "$rd/logs/old.log" "$rd/logs/new.log"
grep -q "^compart logs review: reviewed $(cd "$r" && pwd -P) (no logs) with \"sh -c \"exit 0\"\", in 0h 00m 0.s, ending " "$rr" ||
  failed "logs review: the report says what, when, and how long: $(tail -n 2 "$rr")"
[ "$(sed -n 1p "$rr")" = FINDINGS ] || failed "log-review: kept what the reviewer printed"
grep -qF "\"$(cd "$r" && pwd -P)/\"" "$rr" && failed "log-review: oops, granted a path with a slash"
for want in "\"$(cd "$r" && pwd -P)\"" "\"$rd/logs\"" "PROMPT:" "compart logs list --dir $rd/logs" "DISPLAY:unset"; do
  grep -qF -- "$want" "$rr" || failed "log-review: the reviewer got $want"
done
grep -qF "\"$rd/policy" "$rr" && failed "log-review: granted the reviewed dossier's policy"
for want in "PWD:$rd%%review/work" "POLICY:approvals=none " "POLICY:extends=" "POLICY:log-review=manual " \
  "POLICY:clipboard-out=no " "POLICY:clipboard-in=no "; do
  grep -qxF -- "$want" "$rr" || failed "log-review: the reviewer had $want: $(cat "$rr")"
done
# Afterward its workspace and dossier are gone, but its logs (here,
# compart's messages) are beside its report.
[ ! -e "$rd%%review" ] || failed "log-review: removed the reviewer's dossier"
[ -f "${rr%.md}/compart.log" ] || failed "log-review: kept the reviewer's logs beside its report"
# compart-workspace allows exactly DOSSIERS/KEY%%review/work.
mkdir -p "$rd%%review/work" "$rd%%review/other" "$central/a/b%%review/work"
[ "$(cinfo dossier "$rd%%review/work")" = "$rd%%review" ] || failed "a log reviewer's workspace"
cinfo root "$rd%%review/other" > /dev/null 2>&1 && failed "a workspace in a log reviewer's dossier"
cinfo root "$central/a/b%%review/work" > /dev/null 2>&1 && failed "a log reviewer's workspace below a dossier"
rm -rf "$rd%%review" "$central/a"
# Each review starts fresh: the last reviewer's AGENTS.md is gone, and
# so is what an interrupted review left. And you've been told of this
# one.
mkdir -p "$rd%%review/work"
: > "$rd%%review/work/AGENTS.md"
sleep 1
out="$(review "$cbin/compart" logs review)" || failed "logs review again: $out"
rr="$(ls "$rd/logs/reviews/"*.md | tail -n 1)"
grep -qx PLANTED "$rr" && failed "log-review: the reviewer found what an earlier one left"
out="$(review "$cbin/compart" check)" || :
printf '%s\n' "$out" | grep -q "log review" && failed "compart check: told you of a review you'd seen: $out"
# One that ran on its own (after a session) is told of once, at the
# next check, unless it found nothing.
sleep 1
review "$cbin/compart-log-review" --after 999999999 > /dev/null
out="$(review "$cbin/compart" check)" || :
printf '%s\n' "$out" | grep -q "the log review of .* found something to look at" ||
  failed "compart check: told you of a new review: $out"
# Its summary: up to 5 lines, with control characters made visible.
printf '%s\n' "$out" | grep -qxF '  sum one ^[]52;c;eA==^G' || failed "compart check: showed the summary safely: $out"
printf '%s\n' "$out" | grep -qxF '  sum five' || failed "compart check: showed the summary's fifth line: $out"
printf '%s\n' "$out" | grep -q 'sum six' && failed "compart check: showed more than 5 lines: $out"
printf '%s\n' "$out" | grep -q 'PROMPT:' && failed "compart check: showed what's after the summary: $out"
printf '%s\n' "$out" | grep -q 'run compart logs report' || failed "compart check: said how to see the rest: $out"
out="$(review "$cbin/compart" check)" || :
printf '%s\n' "$out" | grep -q "log review" && failed "compart check: told you of a review twice: $out"
sleep 1
VERDICT=NOTHING review "$cbin/compart-log-review" --after 999999999 > /dev/null
out="$(review "$cbin/compart" check)" || :
printf '%s\n' "$out" | grep -q "log review" && failed "compart check: told you of an empty review: $out"
# after-session starts one when a session ends.
review "$cbin/compart" policy set log-review after-session > /dev/null || failed "policy set log-review"
n="$(ls "$rd/logs/reviews/"*.md | wc -l)"
review "$cbin/compart" sh true > /dev/null || failed "log-review: a session with after-session"
i=0
while [ "$(ls "$rd/logs/reviews/"*.md | wc -l)" -le "$n" ] && [ "$i" -lt 30 ]; do
  sleep 1
  i=$((i + 1))
done
[ "$i" -lt 30 ] || failed "log-review: after-session reviewed after a session: $(cat "$rd/logs/log-review.log")"
# Inside a compartment, compart logs reads only what you name with
# --dir (after the command, or before it), and says why anything else
# can't work.
inside() { (cd "$r" && wsenv COMPART_KEY=x "$cbin/compart" logs "$@" 2>&1); }
inside list --dir "$rd/logs" > /dev/null || failed "compart logs list --dir in a compartment"
inside --dir "$rd/logs" list > /dev/null || failed "compart logs --dir LOGS list in a compartment"
out="$(inside list)" && failed "compart logs list without --dir in a compartment"
printf '%s\n' "$out" | grep -q "name the logs to read with --dir" || failed "compart logs: said why it needs --dir: $out"
out="$(inside review)" && failed "compart logs review in a compartment"
printf '%s\n' "$out" | grep -q "a review can't run inside a compartment" || failed "compart logs review: said why not: $out"
mkdir -m 000 "$wst/unreadable"
out="$(inside list --dir "$wst/unreadable")" && failed "compart logs list of an unreadable directory"
printf '%s\n' "$out" | grep -q "can't read" || failed "compart logs: said it can't read it: $out"
rmdir "$wst/unreadable"
# logs report shows the newest report in full (with control characters
# made visible on a terminal; here, its exact bytes), and marks it seen.
sleep 1
review "$cbin/compart-log-review" --after 999999999 > /dev/null
out="$(review "$cbin/compart" logs report)" || failed "logs report: $out"
printf '%s\n' "$out" | grep -q '^PROMPT:' || failed "logs report: showed the report: $out"
out="$(review "$cbin/compart" check)" || :
printf '%s\n' "$out" | grep -q "log review" && failed "compart check: told you of a review logs report showed: $out"
rm -rf "$r" "$rd" "$fh/.config/compart"

# compart delete DIR: deletes a workspace, everything in it, its
# dossier, and those of the workspaces inside it (and a log reviewer's
# an interrupted review left), only once you say yes on the terminal.
# It refuses a directory with no dossier, a symbolic link, a place no
# agent may start, a running session, and having no terminal to ask.
x="$fh/projects/x1"
mkdir -p "$x/inner" "$fh/projects/x2"
prep "$x"
prep "$x/inner"
prep "$fh/projects/x2"
xd="$(dos "$x")"
mkdir -p "$xd%%review/work"
del() { (cd "$fh/projects" && wsenv setsid -w "$cbin/compart" delete "$@" 2>&1); }
out="$(del "$fh/projects/x2/../nonexistent")" && failed "compart delete: a missing directory"
mkdir -p "$fh/projects/nodossier"
out="$(del "$fh/projects/nodossier")" && failed "compart delete: a directory with no dossier"
printf '%s\n' "$out" | grep -q "isn't a workspace" || failed "compart delete: said it has no dossier: $out"
rmdir "$fh/projects/nodossier"
ln -s x1 "$fh/projects/xlink"
out="$(del "$fh/projects/xlink")" && failed "compart delete: a symbolic link"
printf '%s\n' "$out" | grep -q "symbolic link" || failed "compart delete: said it's a link: $out"
rm "$fh/projects/xlink"
del "$fh/projects" > /dev/null && failed "compart delete: ~/projects"
out="$(del "$x")" && failed "compart delete: with no terminal to ask"
printf '%s\n' "$out" | grep -q "not deleting anything" || failed "compart delete: said it deleted nothing: $out"
[ -d "$x" ] && [ -d "$xd" ] || failed "compart delete: deleted with no answer"
flock -s "$xd/logs/sessions.lock" sleep 3 &
sleep 1
out="$(del "$x")" && failed "compart delete: while a session runs"
printf '%s\n' "$out" | grep -q "a session is running" || failed "compart delete: said a session runs: $out"
wait
# Yes, on a terminal (a pseudo-terminal here).
out="$(cd "$fh/projects" && printf 'y\n' | wsenv python3 -I -c 'import pty, sys; pty.spawn(sys.argv[1:])' \
  "$cbin/compart" delete "$x" 2>&1)" || failed "compart delete: on yes: $out"
[ ! -e "$x" ] && [ ! -e "$xd" ] && [ ! -e "$(dos "$fh/projects")/../$(key "$fh/projects")%x1%inner" ] && [ ! -e "$xd%%review" ] ||
  failed "compart delete: deleted the workspace, its dossier, and those inside it: $out"
[ -d "$fh/projects/x2" ] && [ -d "$(dos "$fh/projects/x2")" ] || failed "compart delete: left other workspaces alone"
rm -rf "$fh/projects/x2" "$(dos "$fh/projects/x2")"

# compart-snapshot: saves tracked files' exact bytes (no repository
# attributes apply), skips a snapshot when nothing changed, writes no
# loose objects, restores (undoably), and refuses to write below a
# planted symlink or while a session runs. compart takes one at launch.
sw="$fh/projects/snap"
mkdir -p "$sw/d"
git init -q "$sw"
printf 'a\n' > "$sw/a"
printf 'b\n' > "$sw/d/b"
printf '* text eol=crlf\n' > "$sw/.gitattributes"
git -C "$sw" add -A 2> /dev/null
git -C "$sw" -c user.name=t -c user.email=t@example.org commit -q -m x
snap() { (cd "$sw" && wsenv setsid -w "$SCRIPT_DIR/bin/compart-snapshot" "$@" 2>&1); }
nsnaps() { snap list | wc -l; }
sstore="$(dos "$sw")/snapshots"
prep "$sw"
snap list | grep -q 'no snapshots' || failed "snapshot: list with none"
printf '#!/bin/sh\n' > "$wst/plant-bin/stub-enter"
(cd "$sw" && wsenv PATH="$wst/plant-bin:$PATH" setsid -w env -u GIT_CONFIG_COUNT "$cbin/compart" sh true > /dev/null 2>&1) || :
[ "$(nsnaps)" = 1 ] || failed "snapshot: compart took one at launch"
snap take > /dev/null || failed "snapshot: take"
touch "$sw/a"
snap take > /dev/null || failed "snapshot: take after touch"
[ "$(nsnaps)" = 1 ] || failed "snapshot: took one with nothing changed"
first="$(snap list | awk '{ print $1 }')"
[ "$(GIT_DIR="$sstore" git cat-file -p "refs/snapshots/$first:a")" = a ] ||
  failed "snapshot: saved a's bytes as they are"
[ -z "$(find "$sstore/objects" -path '*/objects/??/*' -type f)" ] ||
  failed "snapshot: wrote loose objects"
snap refs | grep -q ' refs/heads/' || failed "snapshot: recorded the refs"
printf 'bad\n' > "$sw/a"
rm "$sw/d/b"
out="$(snap diff)"
printf '%s\n' "$out" | grep -qx '+bad' || failed "snapshot: diff showed the change: $out"
out="$(snap restore)" || failed "snapshot: restore: $out"
[ "$(cat "$sw/a")" = a ] && [ "$(cat "$sw/d/b")" = b ] || failed "snapshot: restored the files"
[ "$(nsnaps)" = 2 ] || failed "snapshot: took one before restoring"
# Only the paths you name, relative to the current directory.
printf 'bad\n' > "$sw/a"
printf 'bad\n' > "$sw/d/b"
(cd "$sw" && wsenv setsid -w "$SCRIPT_DIR/bin/compart-snapshot" restore "$first" d/b > /dev/null 2>&1) ||
  failed "snapshot: restore one path"
[ "$(cat "$sw/d/b")" = b ] && [ "$(cat "$sw/a")" = bad ] || failed "snapshot: restored only d/b"
rm -r "$sw/d"
mkdir "$wst/target"
ln -s "$wst/target" "$sw/d"
snap restore "$first" > /dev/null && failed "snapshot: restored below a symlink"
[ -z "$(ls "$wst/target")" ] || failed "snapshot: wrote through a symlink"
rm "$sw/d"
mkdir "$sw/d"
exec 9> "$(dos "$sw")/logs/sessions.lock"
flock -s 9
snap restore > /dev/null && failed "snapshot: restored during a session"
exec 9>&-
snap restore 'HEAD;x' > /dev/null && failed "snapshot: accepted a bad name"
# Pruning keeps the newest 3, and drops older ones past 30 days.
for i in 1 2 3; do
  d="@$(($(date +%s) - (40 + i) * 86400)) +0000"
  c="$(GIT_DIR="$sstore" GIT_COMMITTER_DATE="$d" GIT_AUTHOR_DATE="$d" git -c user.name=o -c user.email=o commit-tree -m old "$(GIT_DIR="$sstore" git mktree < /dev/null)")"
  GIT_DIR="$sstore" git update-ref "refs/snapshots/2000010${i}T000000Z" "$c"
done
printf 'new\n' > "$sw/a"
snap take > /dev/null || failed "snapshot: take with old ones"
snap list | grep -q '^20000101' && failed "snapshot: kept one past 30 days"
[ "$(nsnaps)" -ge 3 ] || failed "snapshot: kept at least 3"

# compart claude refuses a shared login holding real tokens, since
# agents could read them; nono's phantoms (nono_...) are fine.
fcreds="$fh/.local/state/compart/claude-credentials"
mkdir -p "$fcreds"
echo '{"claudeAiOauth": {"accessToken": "sk-ant-oat01-x", "refreshToken": "sk-ant-ort01-x"}}' > "$fcreds/.credentials.json"
[ -z "$(cargs "$fh/projects/p1")" ] || failed "compart claude accepted a real login"
(cd "$fh/projects/p1" && wsenv PATH="$wst/bin:$PATH" "$cbin/compart" claude 2>&1) |
  grep -q 'holds a real Claude login' || failed "compart claude explained a real login"
echo '{"claudeAiOauth": {"accessToken": "sk-ant-oat01-x", "refreshToken": "nono_0123"}}' > "$fcreds/.credentials.json"
[ -n "$(cargs "$fh/projects/p1")" ] || failed "compart claude refused nono's phantom tokens"
rm "$fcreds/.credentials.json"
# It refuses one in the compartment's own ~/.claude too (where Claude
# kept its login before compart set CLAUDE_SECURESTORAGE_CONFIG_DIR),
# or, with no compartment, in yours.
# compart-enter makes that private copy when the agent starts,
# which these runs don't reach, so we make it here.
pclaude="$d1/state/$(printf '%s' "${fh#/}/.claude" | tr '/' '%')"
mkdir -p "$pclaude"
for f in "$pclaude/.credentials.json" "$fh/.claude/.credentials.json"; do
  echo '{"claudeAiOauth": {"accessToken": "sk-ant-oat01-x", "refreshToken": "sk-ant-ort01-x"}}' > "$f"
done
[ -z "$(cargs "$fh/projects/p1")" ] || failed "compart claude accepted a real login in the compartment"
rm "$pclaude/.credentials.json"
[ -n "$(cargs "$fh/projects/p1")" ] || failed "compart claude refused your own login in a compartment"
[ -z "$( (cd "$fh/projects/p1" && wsenv COMPART_DISABLE=1 PATH="$wst/bin:$PATH" "$cbin/compart" claude 2> /dev/null))" ] ||
  failed "compart claude accepted a real login with no compartment"
rm "$fh/.claude/.credentials.json"
# nono sets CLAUDE_SECURESTORAGE_CONFIG_DIR to "" for Claude, overriding
# set_vars, unless it inherits the variable, so compart must set it,
# even over a value you set.
mkdir -p "$wst/env-bin"
printf '#!/bin/sh\nprintf "%%s" "$CLAUDE_SECURESTORAGE_CONFIG_DIR"\n' > "$wst/env-bin/stub-enter"
chmod 755 "$wst/env-bin/stub-enter"
out="$( (cd "$fh/projects/p1" && wsenv CLAUDE_SECURESTORAGE_CONFIG_DIR=/elsewhere PATH="$wst/env-bin:$PATH" "$cbin/compart" claude 2> /dev/null))"
[ "$out" = "$fcreds" ] || failed "compart claude set CLAUDE_SECURESTORAGE_CONFIG_DIR to '$out'"
jq -e '.environment.set_vars | has("CLAUDE_SECURESTORAGE_CONFIG_DIR") | not' profiles/compart-claude.json > /dev/null ||
  failed "profiles/compart-claude.json sets CLAUDE_SECURESTORAGE_CONFIG_DIR, which nono ignores"
# compart move (compart-workspace's) moves a workspace with its
# dossier, and the dossiers of the workspaces inside it, recording
# where each is now; it refuses while a session runs in one, or onto
# something that exists. A workspace moved without it leaves an orphan.
mv_ws() { run_ws "$fh/other" compart-workspace "$@" 2> /dev/null; }
sub1="$(dos "$fh/projects/p1/sub")"
mv_ws move "$fh/projects/p1" "$fh/projects/p1b" || failed "move"
[ -d "$fh/projects/p1b/sub" ] && [ ! -e "$d1" ] && [ ! -e "$sub1" ] || failed "move moved the workspace and its dossiers"
[ "$(cat "$(dos "$fh/projects/p1b")/workspace")" = "$fhp/projects/p1b" ] &&
  [ "$(cat "$(dos "$fh/projects/p1b/sub")/workspace")" = "$fhp/projects/p1b/sub" ] ||
  failed "move recorded where the workspaces are now"
[ -z "$(mv_ws orphans)" ] || failed "orphans listed a moved workspace: $(mv_ws orphans)"
exec 9> "$(dos "$fh/projects/p1b")/logs/sessions.lock"
flock -s 9
mv_ws mv "$fh/projects/p1b" "$fh/projects/p1" && failed "move moved a workspace during a session"
exec 9>&-
mkdir "$fh/projects/p4"
mv_ws mv "$fh/projects/p1b" "$fh/projects/p4" && failed "move moved onto a directory that exists"
rmdir "$fh/projects/p4"
(cd "$fh/other" && wsenv "$cbin/compart" mv "$fh/projects/p1b" "$fh/projects/p1" 2> /dev/null) ||
  failed "compart mv"
[ -d "$d1/state" ] || failed "mv moved the dossier back"
prep "$fh/sensitive/s1"
mv "$fh/sensitive/s1" "$fh/sensitive/s1b"
[ "$(mv_ws orphans)" = "$ds1" ] || failed "orphans listed a dossier left behind"
[ "$(cd "$fh/other" && wsenv "$cbin/compart" orphans 2> /dev/null)" = "$ds1" ] || failed "compart orphans"
# A new workspace then notes, before you answer, that you may have
# moved it.
mkdir "$fh/projects/p5"
case "$(run_ws "$fh/projects/p5" compart-workspace prepare --yes 2>&1)" in
  *"if you moved"*) ;; *) failed "prepare didn't note a possible move, with a dossier left behind" ;; esac
rm -r "$(dos "$fh/projects/p5")" "$fh/projects/p5"
mv "$fh/sensitive/s1b" "$fh/sensitive/s1"

step "clipboard (lib/clipboard and compart-display-clipboard)"
# The shims, through the handler, each run per connection as
# compart-display does, but with no sandbox, the policy in $cpol, and a
# stand-in xclip: it saves what it's given, or prints "from desktop",
# and its types, which mark it as a password manager's secret while
# $wst/secret exists. While $wst/hang exists, it never answers.
cdir="$dr/clip"
cpol="$wst/clip-policy"
mkdir -p "$cdir" "$cpol" "$wst/clip-bin"
cat > "$wst/clip-bin/xclip" << EOF
#!/bin/sh
case " \$* " in
  *" -o "*) [ ! -e "$wst/hang" ] || exec sleep 30 ;;
esac
case " \$* " in
  *" TARGETS "*) [ ! -e "$wst/secret" ] || echo x-kde-passwordManagerHint; echo UTF8_STRING ;;
  *" -o "*) printf "from desktop" ;;
  *) cat > "$wst/copied" ;;
esac
EOF
chmod 755 "$wst/clip-bin/xclip"
# compart paste-in's part: your clipboard's text goes to weston's.
rm -f "$wst/copied"
env PATH="$wst/clip-bin:$PATH" TMPDIR="$wst" DESKTOP_DISPLAY=:0 WESTON_DISPLAY=:1 \
  sh "$SCRIPT_DIR/bin/compart-display-copy" paste-in &&
  [ "$(cat "$wst/copied")" = "from desktop" ] || failed "compart-display-copy paste-in"
# You choose what to paste in, so a password manager's secret goes too.
: > "$wst/secret"
rm -f "$wst/copied"
env PATH="$wst/clip-bin:$PATH" TMPDIR="$wst" DESKTOP_DISPLAY=:0 WESTON_DISPLAY=:1 \
  sh "$SCRIPT_DIR/bin/compart-display-copy" paste-in &&
  [ "$(cat "$wst/copied")" = "from desktop" ] || failed "compart-display-copy paste-in, a secret"
rm -f "$wst/secret"
# A clipboard that never answers: we give up, saying so.
: > "$wst/hang"
rm -f "$wst/copied"
out="$(env PATH="$wst/clip-bin:$PATH" TMPDIR="$wst" DESKTOP_DISPLAY=:0 WESTON_DISPLAY=:1 CLIPBOARD_WAIT=1 \
  sh "$SCRIPT_DIR/bin/compart-display-copy" paste-in 2>&1)" && failed "compart-display-copy paste-in, no answer"
case "$out" in *"didn't answer"*) ;; *) failed "compart-display-copy paste-in, no answer, said: $out" ;; esac
[ ! -e "$wst/copied" ] || failed "compart-display-copy paste-in, no answer, copied"
rm -f "$wst/hang"
if ! command -v systemd-socket-activate > /dev/null || [ "${#cdir}" -gt 90 ]; then
  echo "SKIPPED: the clipboard (no systemd-socket-activate, or $cdir is too long for a socket)."
else
  cpids=""
  for p in out in; do
    systemd-socket-activate --accept --inetd --listen="$cdir/clipboard-$p" \
      env PATH="$wst/clip-bin:$PATH" CLIPBOARD_POLICY="$cpol" DESKTOP_DISPLAY=:0 TMPDIR="$wst" CLIPBOARD_WAIT=1 \
      sh "$SCRIPT_DIR/bin/compart-display-clipboard" "$p" 2> /dev/null &
    cpids="$cpids $!"
  done
  i=0
  while { [ ! -S "$cdir/clipboard-out" ] || [ ! -S "$cdir/clipboard-in" ]; } && [ "$i" -lt 50 ]; do
    sleep 0.1
    i=$((i + 1))
  done
  copy() { COMPART_DISPLAY_DIR="$cdir" "$SCRIPT_DIR/lib/clipboard/wl-copy" "$@"; }
  paste() { COMPART_DISPLAY_DIR="$cdir" "$SCRIPT_DIR/lib/clipboard/wl-paste" "$@"; }
  printf '# A comment.\n\nyes\n' > "$cpol/clipboard-out"
  echo yes > "$cpol/clipboard-in"
  printf 'a\n' | copy -n && [ "$(cat "$wst/copied")" = a ] || failed "wl-copy -n, from standard input"
  copy hello world && [ "$(cat "$wst/copied")" = "hello world" ] || failed "wl-copy TEXT"
  rm -f "$wst/copied"
  echo x | copy --primary && [ ! -e "$wst/copied" ] || failed "wl-copy --primary copied"
  echo x | copy -t image/png 2> /dev/null && failed "wl-copy copied an image"
  [ "$(paste)" = "from desktop" ] || failed "wl-paste"
  [ "$(paste -n | od -c | tail -c 3)" != '\n' ] || failed "wl-paste -n"
  paste -l | grep -qx UTF8_STRING || failed "wl-paste --list-types"
  [ -z "$(paste --primary)" ] || failed "wl-paste --primary pasted"
  paste -t image/png > /dev/null 2>&1 && failed "wl-paste pasted an image"
  : > "$wst/secret"
  out="$(paste 2> /dev/null)" && [ -z "$out" ] || failed "wl-paste: a password manager's secret, but not quietly empty ($out)"
  rm -f "$wst/secret"
  # A clipboard that never answers: the handler gives up after
  # CLIPBOARD_WAIT, well before wl-paste's own 10 seconds.
  : > "$wst/hang"
  start="$(date +%s)"
  out="$(paste 2> /dev/null)" && [ -z "$out" ] || failed "wl-paste: no answer, but not quietly empty ($out)"
  [ "$(($(date +%s) - start))" -lt 5 ] || failed "wl-paste: no answer, and the handler didn't give up"
  rm -f "$wst/hang"
  # Refused: wl-copy fails, saying why; wl-paste succeeds with nothing.
  # Each request reads the policy, so a change applies at once.
  echo no > "$cpol/clipboard-out"
  echo no > "$cpol/clipboard-in"
  echo x | copy 2>&1 | grep -q "clipboard-out" || failed "wl-copy: refused, saying why"
  [ ! -e "$wst/copied" ] || failed "wl-copy copied, though refused"
  out="$(paste 2> /dev/null)" && [ -z "$out" ] || failed "wl-paste: refused, but not quietly empty ($out)"
  # Too much text, and no compart.
  rm -f "$cpol/clipboard-out"
  echo yes > "$cpol/clipboard-out"
  head -c 1048577 /dev/zero | tr '\0' x | copy 2>&1 | grep -q "more than" || failed "wl-copy: too much"
  echo x | COMPART_DISPLAY_DIR="$wst/none" "$SCRIPT_DIR/lib/clipboard/wl-copy" 2> /dev/null && failed "wl-copy with no socket"
  # shellcheck disable=SC2086 # PIDs.
  kill $cpids 2> /dev/null || :
fi

step "xdg-open (lib/shims)"
# A web page's URL is shown, not opened (with no terminal, on stderr);
# anything else goes to the real xdg-open.
mkdir -p "$tmp/xo-bin"
printf '#!/bin/sh\necho "real $*"\n' > "$tmp/xo-bin/xdg-open"
chmod 755 "$tmp/xo-bin/xdg-open"
xo() { PATH="$SCRIPT_DIR/lib/shims:$tmp/xo-bin:$PATH" setsid -w xdg-open "$@"; }
out="$(xo 'https://example.com/a?b=c' 2>&1)" || failed "xdg-open of a URL failed"
case "$out" in *'  https://example.com/a?b=c'*) ;; *) failed "xdg-open didn't show the URL: $out" ;; esac
case "$out" in *real*) failed "xdg-open opened a URL with the real one" ;; esac
[ "$(xo "$tmp/x.pdf" 2> /dev/null)" = "real $tmp/x.pdf" ] || failed "xdg-open of a file doesn't run the real one"
xo "$(printf 'https://e.com/\033]52;c;eA==\a')" > /dev/null 2>&1 && failed "xdg-open showed a URL with control characters"
xo 'https://e.com/a b' > /dev/null 2>&1 && failed "xdg-open showed a URL with a space"
# A sign-in that returns to this loopback: it asks for the address the
# browser couldn't load (here, on a pseudo-terminal, from script), and
# loads it, but only at the port the URL named.
xo_return() { # PASTED: run xdg-open on a URL that returns to $xo_port.
  (sleep 1 && printf '%s\n' "$1" && sleep 3) |
    env -u WAYLAND_DISPLAY PATH="$SCRIPT_DIR/lib/shims:$PATH" script -qec \
      "xdg-open 'https://e.com/a?redirect_uri=http%3A%2F%2F127.0.0.1%3A$xo_port%2Fcb&state=s'; sleep 3" /dev/null > /dev/null
}
python3 -I tests/one-request-server.py "$tmp/xo-port" "$tmp/xo-got" &
xo_srv=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do [ -s "$tmp/xo-port" ] || sleep 0.2; done
xo_port="$(cat "$tmp/xo-port")"
xo_return "http://127.0.0.1:1/cb?code=wrong"
[ ! -e "$tmp/xo-got" ] || failed "xdg-open loaded a returned address at another port"
xo_return "http://127.0.0.1:$xo_port/cb?code=abc"
[ "$(cat "$tmp/xo-got" 2> /dev/null)" = "/cb?code=abc" ] || failed "xdg-open didn't deliver a sign-in's returned address"
kill "$xo_srv" 2> /dev/null || :
wait "$xo_srv" 2> /dev/null || :

step "systemd-run (lib/shims)"
# A stand-in for the real one, after ours in PATH, for --version.
mkdir -p "$tmp/sr-bin" "$tmp/sr-dir"
printf '#!/bin/sh\necho "real $*"\n' > "$tmp/sr-bin/systemd-run"
chmod 755 "$tmp/sr-bin/systemd-run"
sr() { PATH="$SCRIPT_DIR/lib/shims:$tmp/sr-bin:$PATH" HOME="$tmp/sr-dir" systemd-run "$@"; }
[ "$(sr --version)" = "real --version" ] || failed "systemd-run --version runs the real one"
# Ptyxis's command line, but with a command that shows what it got.
out="$(cd "$tmp" && sr --user --scope --collect --quiet --same-dir --unit=ptyxis-spawn-1 \
  -E A=1 -EB=2 --setenv=C=3 -p X=y sh -c 'echo "$(pwd -P) $A$B$C $*"' x --user -q)"
[ "$out" = "$(cd "$tmp" && pwd -P) 123 --user -q" ] || failed "systemd-run --user --scope runs the command here ($out)"
(sr --user --scope sh -c 'exit 3') && failed "systemd-run lost the exit status"
[ $? -eq 3 ] || failed "systemd-run changed the exit status"
[ "$(sr --user --wait pwd -P)" = "$(cd "$tmp/sr-dir" && pwd -P)" ] || failed "systemd-run: a service starts in HOME"
[ "$(sr --user --pipe --working-directory=/ pwd)" = / ] || failed "systemd-run --working-directory"
[ "$(sr --user --scope --nice 5 nice)" = 5 ] || failed "systemd-run --nice"
rm -f "$tmp/sr-dir/bg"
sr --user touch bg || failed "systemd-run: a service in the background"
for _ in 1 2 3 4 5; do [ -e "$tmp/sr-dir/bg" ] || sleep 1; done
[ -e "$tmp/sr-dir/bg" ] || failed "systemd-run: the background service didn't run"
for bad in "--scope true" "--user --on-active=5 true" "--user -H h true" "--user --uid=root true" "--user --scope"; do
  # shellcheck disable=SC2086 # Split on purpose.
  sr $bad 2> /dev/null && failed "systemd-run accepted $bad"
done

step "compart-grant-check (files every compartment would share)"
# A stand-in nono shows one profile, "p", that grants paths to write. A
# directory nothing covers (/h/.newdir) needn't be warned about, since
# compart-enter makes it private; an uncovered file must be.
gc="$tmp/grant-check"
mkdir -p "$gc/bin" "$gc/ws"
gcws="$(cd "$gc/ws" && pwd -P)"
{
  printf '#!/bin/sh\n[ "$3" = p ] || exit 1\ncat << '"'JSON'"'\n'
  printf '{"filesystem": {"grants": [\n'
  printf '  {"access": "readwrite", "type": "file", "path": "/dev/null"},\n'
  printf '  {"access": "readwrite", "type": "directory", "path": "/proc/1/fd"},\n'
  printf '  {"access": "readwrite", "type": "directory", "path": "%s"},\n' "$gcws"
  printf '  {"access": "read", "type": "file", "path": "/h/readonly"},\n'
  printf '  {"access": "readwrite", "type": "file", "path": "/h/.cache/x"},\n'
  printf '  {"access": "write", "type": "file", "path": "/h/shared"},\n'
  printf '  {"access": "readwrite", "type": "directory", "path": "/h/.newdir"},\n'
  printf '  {"access": "readwrite", "type": "file", "path": "/h/.pi"},\n'
  printf '  {"access": "readwrite", "type": "file", "path": "/h/.private-parent"}]}}\n'
  printf 'JSON\n'
} > "$gc/bin/nono"
chmod 755 "$gc/bin/nono"
# A copy of compart, with its own compartment-paths.
mkdir "$gc/c"
cp -R bin lib "$gc/c/"
printf '%s\n' '# a comment' 'private ~/.cache' 'shared ~/shared' 'private ~/.pi/agent/sessions' 'private ~/.private-parent/x' > "$gc/c/lib/compartment-paths"
grantcheck() { (cd "$gc/ws" && HOME=/h PATH="$gc/bin:$PATH" "$gc/c/bin/compart-grant-check" "$@" 2>&1); }
out="$(grantcheck p missing)" && failed "compart-grant-check passed uncovered paths"
[ "$(printf '%s\n' "$out" | sed 1d)" = "  p: /h/.pi
  p: /h/.private-parent" ] || failed "compart-grant-check warned about: $out"
printf 'ro ~/.pi\nro ~/.private-parent\n' >> "$gc/c/lib/compartment-paths"
out="$(grantcheck p)" || failed "compart-grant-check warned about covered paths: $out"
# Each harness's file sets its profile, and in "profile" mode does
# nothing else (compart check reads them all that way). Test only
# what compart would run as a harness: a name of lowercase letters,
# digits, and "-" (see harness_file in bin/compart), which excludes
# README.md and anything else here that isn't a harness.
for h in harnesses/*; do
  case "${h##*/}" in *[!a-z0-9-]*) continue ;; esac
  out="$(harness_mode=profile; profile=""; . "$h" < /dev/null; printf '%s' "$profile")"
  case "$out" in '' | *[!a-z0-9/-]*) failed "$h: profile mode gave '$out'" ;; esac
done
# Every harness that runs an AI agent (all but sh, a plain shell) has
# its transcripts copied: lib/transcript-stores has a store named for
# it: NAME, NAME-SOMETHING (goose-cli for goose), or a prefix of NAME
# before a "-" (agy for agy-gui). See AGENTS.md.
stores="$(awk '!/^#/ && NF { print $1 }' lib/transcript-stores)"
for h in harnesses/*; do
  hn="${h##*/}"
  case "$hn" in sh | *[!a-z0-9-]*) continue ;; esac
  covered=false
  for s in $stores; do
    case "$hn" in "$s" | "$s"-*) covered=true ;; esac
    case "$s" in "$hn"-*) covered=true ;; esac
  done
  "$covered" || failed "$h: no store for its transcripts in lib/transcript-stores"
done
# The real profiles, where nono, its packs, and ours are installed.
if command -v nono > /dev/null && nono profile list 2> /dev/null > "$tmp/nono-profiles" &&
  grep -q 'nolabs-ai/goose' "$tmp/nono-profiles" && grep -q 'compart-sh' "$tmp/nono-profiles"; then
  # (compart-gemini and compart-agy are newer, so they may not be installed yet.)
  gemini_profile=""
  ! grep -q 'compart-gemini' "$tmp/nono-profiles" || gemini_profile=compart-gemini
  agy_profile=""
  ! grep -q 'compart-agy-ide' "$tmp/nono-profiles" || agy_profile="compart-agy compart-agy-gui compart-agy-ide"
  # shellcheck disable=SC2086 # $agy_profile splits on purpose.
  bin/compart-grant-check compart-sh compart-claude nolabs-ai/pi nolabs-ai/goose ${gemini_profile:+"$gemini_profile"} $agy_profile ||
    failed "compartment-paths doesn't cover the profiles' grants"
  # Every launch adds compart's profile (--extends compart), which must
  # mediate sockets; and no layer after it may set the value to "off",
  # since the selected profile's layers override the bases'.
  shown="$(nono profile show compart --json 2> /dev/null || :)"
  printf '%s' "$shown" | jq -e '.linux.af_unix_mediation == "pathname"' > /dev/null ||
    failed "the installed compart profile doesn't mediate Unix sockets (run install.sh?)"
  for prof in compart-sh compart-claude nolabs-ai/pi; do
    shown="$(nono profile show "$prof" --json 2> /dev/null || :)"
    printf '%s' "$shown" | jq -e '.linux.af_unix_mediation != "off"' > /dev/null ||
      failed "nono profile $prof sets af_unix_mediation to \"off\", which would override compart's at launch"
  done
  # And compart's profile really brings mediation to the profiles that
  # set none of their own: a connect to nono's state, which no profile
  # can grant, is unmediated without compart's profile and denied with
  # it. (compart-sh mediates on its own, so it's not one of these.)
  for prof in compart-claude nolabs-ai/pi nolabs-ai/goose; do
    nono profile show "$prof" > /dev/null 2>&1 || continue
    # sed -n 1p, not head -1: head closes the pipe after the first line,
    # and nono 0.84.0 aborts (core dumped) when its output pipe closes
    # early. sed reads the whole stream, so nothing closes early.
    without="$(nono why --profile "$prof" --unix-socket "$HOME/.local/state/nono/mediation-probe.sock" --socket-op connect 2>&1 | sed -n 1p)"
    [ "$without" = UNMEDIATED ] ||
      failed "nono profile $prof mediates sockets without compart's profile; this check assumes it doesn't"
    with="$(nono why --extends compart --profile "$prof" --unix-socket "$HOME/.local/state/nono/mediation-probe.sock" --socket-op connect 2>&1 | sed -n 1p)"
    [ "$with" = DENIED ] || failed "compart's profile doesn't mediate $prof's socket connects (got $with)"
  done
fi

step "tests/report.sh (how test scripts end)"
# A failed or stopped test keeps its scratch files for you to examine,
# says where they are, and keeps its failing status; a pass removes
# them.
for how in "report_end 1 2" false; do
  mkdir -p "$tmp/report-kept"
  status=0
  out="$(sh -c 'set -e; . ./tests/report.sh; report_begin demo; trap "report_on_exit; report_clean \"$1\"" EXIT; '"$how" sh "$tmp/report-kept" 2>&1)" || status=$?
  [ "$status" -eq 1 ] || failed "tests/report.sh: '$how' exited with $status, not 1"
  [ -e "$tmp/report-kept" ] || failed "tests/report.sh: '$how' removed its files"
  case "$out" in *"Kept $tmp/report-kept for you to examine"*) ;; *) failed "tests/report.sh: '$how' didn't say what it kept: $out" ;; esac
  rm -rf "$tmp/report-kept"
done
mkdir -p "$tmp/report-kept"
out="$(sh -c 'set -e; . ./tests/report.sh; report_begin demo; trap "report_on_exit; report_clean \"$1\"" EXIT; report_end 0 3' sh "$tmp/report-kept")"
[ "$out" = "PASSED: demo: all 3 checks passed." ] || failed "tests/report.sh: a pass said: $out"
[ ! -e "$tmp/report-kept" ] || failed "tests/report.sh: a pass kept its files"
# A pass also removes what earlier runs kept, and what they tracked,
# except runs still going (holding their lock) and paths it wouldn't
# track itself.
if command -v flock > /dev/null; then
  sb="$tmp/sweep"
  mkdir -p "$sb/demo/old" "$sb/demo/live" "$sb/demo/nolock" "$sb/out/old" "$sb/other/old"
  : > "$sb/demo/old/.report-lock"
  printf '%s\n' "$sb/out/old" "$sb/other/old" "$sb/out/.." > "$sb/demo/old/.report-paths"
  : > "$sb/demo/live/.report-lock"
  flock "$sb/demo/live/.report-lock" env -u REPORT_TMPDIR TMPDIR="$sb" sh -c 'set -e; . ./tests/report.sh; report_begin demo "$1"
    o="$1/out/new"; mkdir "$o"; report_track "$o"; trap "report_on_exit; report_clean \"\$o\"" EXIT; report_end 0 1' sh "$sb" > /dev/null
  left="$(cd "$sb" && echo demo/* out/* other/*)"
  [ "$left" = "demo/live demo/nolock out/* other/old" ] || failed "tests/report.sh: a pass left $left"
fi

step "missing or empty installed files (e.g., after a crash during setup)"
# Each stops the launch, naming the file, before anything obscure fails.
mkdir -p "$fh/projects/p9"
for f in compartment-paths netns-resolv.conf new-session-keyring workspace-forbidden; do
  rm -rf "$tmp/e"
  mkdir "$tmp/e"
  cp -R bin lib "$tmp/e/"
  : > "$tmp/e/lib/$f"
  case "$f" in
    workspace-forbidden)
      (cd "$fh/projects/p9" && wsenv "$tmp/e/bin/compart-workspace" key 2>&1) |
        grep -q "missing, empty, or unreadable" || failed "compart-workspace with an empty $f"
      ;;
    *)
      (cd "$fh/projects/p9" && wsenv "$tmp/e/bin/compart-enter" --dry-run cmd 2>&1) |
        grep -q "$f is missing or empty, so not starting; reinstall compart" || failed "compart-enter with an empty $f"
      ;;
  esac
done

step "transcripts (compart-transcripts)"
# A fake HOME and dossier: the compartment's copies of ~/.claude and
# ~/.pi/agent/sessions, named as compart-enter names them.
th="$tmp/th"
td="$tmp/tdossier"
mkdir -p "$th" "$td/logs" "$td/state"
thp="$(cd "$th" && pwd -P)"
cc="$td/state/$(printf '%s' "${thp#/}/.claude" | tr '/' '%')"
pc="$td/state/$(printf '%s' "${thp#/}/.pi/agent/sessions" | tr '/' '%')"
mkdir -p "$cc/projects/-w" "$pc/--w--"
tr_out="$td/logs/transcripts"
tsite="$tmp/tsite"
mkdir -p "$tsite"
trc() { HOME="$thp" COMPART_SITE_DIR="$tsite" bin/compart-transcripts copy "$td" "${1:-30}"; }
# events: the event log, all of it.
events() { cat "$tr_out"/events-*.log 2> /dev/null || :; }
printf '{"a":1}\n' > "$cc/projects/-w/s1.jsonl"
printf '{"p":1}\n' > "$pc/--w--/p1.jsonl"
echo notes > "$cc/projects/-w/notes.txt"
mkdir "$cc/projects/-v"
printf '{}\n' > "$cc/projects/-v/v.jsonl"
trc || failed "compart-transcripts copy"
[ -s "$tr_out/claude/-v%2Fv.jsonl" ] || failed "a transcript in a second directory is copied"
m1="$tr_out/claude/-w%2Fs1.jsonl"
[ "$(cat "$m1" 2> /dev/null)" = '{"a":1}' ] || failed "a transcript is copied"
[ "$(cat "$tr_out/pi/--w--%2Fp1.jsonl" 2> /dev/null)" = '{"p":1}' ] || failed "pi's transcript is copied"
[ ! -e "$tr_out/claude/-w%2Fnotes.txt" ] || failed "a file not *.jsonl is copied"
# A site's own stores are copied too, with the same rules.
echo 'site-notes ~/.claude/projects *.txt' > "$tsite/transcript-stores"
trc || failed "compart-transcripts copy, with a site's store"
[ "$(cat "$tr_out/site-notes/-w%2Fnotes.txt" 2> /dev/null)" = notes ] || failed "a site's store is copied"
echo 'claude ~/.claude/projects *.txt' > "$tsite/transcript-stores"
trc 2> /dev/null && failed "a site's store may reuse a name"
echo 'outside ~/.ssh *' > "$tsite/transcript-stores"
trc 2> /dev/null && failed "a site's store may be outside every private path"
rm "$tsite/transcript-stores"
[ "$(stat -c %a "$tr_out")" = 700 ] || failed "logs/transcripts is private"
printf '{"a":2}\n' >> "$cc/projects/-w/s1.jsonl"
trc
[ "$(wc -l < "$m1")" -eq 2 ] || failed "what's appended is copied"
trc
[ "$(wc -l < "$m1")" -eq 2 ] || failed "an unchanged transcript is copied again"
[ -z "$(events)" ] || failed "events with nothing to report: $(events)"
# Shrunk: the new copy has all of it; the old one stays.
printf '{"b":1}\n' > "$cc/projects/-w/s1.jsonl"
trc 2> "$tmp/tr-err"
grep -q 's1.jsonl: source shrank' "$tmp/tr-err" || failed "a shrunk source is a warning"
[ "$(wc -l < "$m1")" -eq 2 ] || failed "the first copy stays after the source shrinks"
[ "$(cat "$m1.2" 2> /dev/null)" = '{"b":1}' ] || failed "a shrunk source is copied anew"
events | grep -q 'shrank from 16 to 8 bytes' || failed "a shrunk source is an event"
# Rewritten in place, as long or longer.
printf '{"c":1}\n{"c":2}\n' > "$cc/projects/-w/s1.jsonl"
trc 2> "$tmp/tr-err"
grep -q 'source rewritten before byte 8' "$tmp/tr-err" || failed "a rewritten source is a warning"
[ "$(wc -l < "$m1.3" 2> /dev/null)" -eq 2 ] || failed "a rewritten source is copied anew"
events | grep -q 'rewritten before byte 8' || failed "a rewritten source is an event"
# Replaced by another file (rename).
cp "$cc/projects/-w/s1.jsonl" "$cc/projects/-w/new"
printf '{"c":3}\n' >> "$cc/projects/-w/new"
mv "$cc/projects/-w/new" "$cc/projects/-w/s1.jsonl"
trc 2> "$tmp/tr-err"
grep -q 'source replaced by another file' "$tmp/tr-err" || failed "a replaced source is a warning"
[ "$(wc -l < "$m1.4" 2> /dev/null)" -eq 3 ] || failed "a replaced source is copied anew"
events | grep -q 'replaced by another file' || failed "a replaced source is an event"
rm "$cc/projects/-w/s1.jsonl"
trc
events | grep -q 's1.jsonl: source deleted' || failed "a deleted source is an event"
[ -s "$m1.4" ] || failed "a deleted source's copy stays"
# What no harness does, and would hide later entries, is an event once
# while it lasts, and a warning at the next copy.
echo secret > "$th/secret.jsonl"
ln -s "$th/secret.jsonl" "$cc/projects/-w/link.jsonl"
ln -s "$th" "$cc/projects/dirlink"
ln "$th/secret.jsonl" "$cc/projects/-w/hard.jsonl"
mkfifo "$cc/projects/-w/fifo.jsonl"
printf '{}\n' > "$cc/projects/-w/locked.jsonl"
tampering="link.jsonl: is a symlink|dirlink: is a symlink|hard.jsonl: has another hard link|fifo.jsonl: isn't a regular file"
# Permissions don't stop root.
if [ "$(id -u)" -ne 0 ]; then
  chmod 000 "$cc/projects/-w/locked.jsonl" "$cc/projects/-v"
  tampering="$tampering|locked.jsonl: can't be read|-v: is a directory that can't be read"
fi
trc 2> "$tmp/tr-err"
! grep -rq secret "$tr_out" || failed "a symlink or hard link is copied"
grep -q "may hide what an agent did" "$tmp/tr-err" || failed "tampering is a warning: $(cat "$tmp/tr-err")"
old_ifs="$IFS"
IFS='|'
for want in $tampering; do
  grep -qF -- "$want" "$tmp/tr-err" || failed "tampering is a warning: $want"
done
IFS="$old_ifs"
! events | grep -q 'v.jsonl: source deleted' || failed "a file in an unreadable directory is called deleted"
trc 2> "$tmp/tr-err"
[ ! -s "$tmp/tr-err" ] || failed "a warning is repeated: $(cat "$tmp/tr-err")"
[ "$(events | grep -c 'hard.jsonl: has another hard link')" -eq 1 ] || failed "tampering is one event while it lasts"
chmod 700 "$cc/projects/-v"
chmod 600 "$cc/projects/-w/locked.jsonl"
rm "$cc/projects/-w/link.jsonl" "$cc/projects/-w/hard.jsonl" "$cc/projects/-w/fifo.jsonl" "$cc/projects/dirlink"
trc 2> /dev/null
events | grep -q 'hard.jsonl: looks as a harness leaves it again' || failed "the end of tampering is an event"
# Odd names can't escape logs/transcripts or collide.
nl="$(printf 'a\nb.jsonl')"
printf '{}\n' > "$cc/projects/-w/$nl"
printf '{}\n' > "$cc/projects/-w/%2F.jsonl"
trc
[ -s "$tr_out/claude/-w%2Fa%0Ab.jsonl" ] && [ -s "$tr_out/claude/-w%2F%252F.jsonl" ] ||
  failed "odd names are copied under their encoded names"
# The cap: copying stops, says so, and resumes once there's room.
printf '%01000d\n' 0 > "$pc/--w--/big.jsonl"
HOME="$thp" COMPART_TRANSCRIPTS_MAX_BYTES=600 bin/compart-transcripts copy "$td" 30 2> "$tmp/tr-err" || :
grep -q 'stopped copying' "$tmp/tr-err" || failed "a full transcripts directory is a warning"
events | grep -q 'transcripts are full' || failed "a full transcripts directory is an event"
trc
[ "$(wc -c < "$tr_out/pi/--w--%2Fbig.jsonl")" -eq 1001 ] || failed "copying resumes once there's room"
# Aging: a copy that hasn't grown in DAYS days goes, and its state with
# it once its source is gone.
touch -d '40 days ago' "$m1" "$m1.2" "$m1.3" "$m1.4"
trc
[ ! -e "$m1" ] && [ ! -e "$m1.4" ] || failed "old copies are deleted"
[ -e "$tr_out/pi/--w--%2Fp1.jsonl" ] || failed "a recent copy is kept"
! grep -q 's1.jsonl' "$tr_out/.state.json" || failed "a deleted, aged-out source is forgotten"
# A store too deep to walk is an event once, not at every pass.
deep="$pc/d"
i=0
while [ "$i" -lt 13 ]; do deep="$deep/d"; i=$((i + 1)); done
mkdir -p "$deep"
trc
trc
[ "$(events | grep -c 'pi: unreadable')" -eq 1 ] || failed "a store too deep is one event: $(events)"
rm -rf "$pc/d"
# gzip: a copy that hasn't grown in a day is gzipped, keeping its
# mtime; one that grows again gets another gzip member; a rewrite is
# still caught.
mp="$tr_out/pi/--w--%2Fp1.jsonl"
touch -d '2 days ago' "$mp"
trc 2> /dev/null
[ -s "$mp.gz" ] && [ ! -e "$mp" ] || failed "an idle copy is gzipped"
[ "$(gzip -dc "$mp.gz")" = '{"p":1}' ] || failed "a gzipped copy holds the same"
[ "$(find "$mp.gz" -mtime +1)" = "$mp.gz" ] || failed "a gzipped copy keeps its mtime"
printf '{"p":2}\n' >> "$pc/--w--/p1.jsonl"
trc
[ "$(gzip -dc "$mp.gz" | wc -l)" -eq 2 ] || failed "a gzipped copy grows by another member"
printf '{"q":1}\n{"q":2}\n' > "$pc/--w--/p1.jsonl"
trc 2> "$tmp/tr-err"
grep -q 'p1.jsonl: source rewritten before byte 16' "$tmp/tr-err" || failed "a rewrite after gzip is caught: $(cat "$tmp/tr-err")"
: > "$tr_out/events-2000-01-01.log"
trc
[ -e "$tr_out/events-2000-01-01.log.gz" ] || failed "a past day's event log is gzipped"
# goose: its CLI's log, and its LLM requests, which it renames from
# llm_request.UUID.jsonl to .0, shifting .0-.8 to .1-.9.
gs="$td/state/$(printf '%s' "${thp#/}/.local/state/goose" | tr '/' '%')"
mkdir -p "$gs/logs/cli/2026-12-14"
printf '{"cli":1}\n' > "$gs/logs/cli/2026-12-14/run.log"
# goose_request N: make goose's Nth request, which repeats those before.
goose_request() {
  gr_i=1
  {
    printf '{"model_config":{},"input":{"messages":['
    while [ "$gr_i" -le "$1" ]; do printf '{"n":%d,"text":"%0400d"},' "$gr_i" "$gr_i"; gr_i=$((gr_i + 1)); done
    printf '{}]}}\n{"data":"answer %d"}\n' "$1"
  } > "$gs/logs/llm_request.0123-uuid.jsonl"
  gr_i=8
  while [ "$gr_i" -ge 0 ]; do
    [ ! -e "$gs/logs/llm_request.$gr_i.jsonl" ] || mv "$gs/logs/llm_request.$gr_i.jsonl" "$gs/logs/llm_request.$((gr_i + 1)).jsonl"
    gr_i=$((gr_i - 1))
  done
  mv "$gs/logs/llm_request.0123-uuid.jsonl" "$gs/logs/llm_request.0.jsonl"
}
logs() { HOME="$thp" bin/compart-logs --dir "$td/logs" "$@"; }
gl="$tr_out/goose-llm"
if python3 -I -c 'import compression.zstd' 2> /dev/null; then zst=.zst; else zst=.gz; fi
# TRANSITION(2026-12-21): older chained copies go.
mkdir -p "$gl"
: > "$gl/000001.key.jsonl.zst"
: > "$gl/.prev"
goose_request 1
printf '{"temp":1}\n' > "$gs/logs/llm_request.9999-uuid.jsonl"
trc 2> "$tmp/tr-err"
[ "$(logs show transcripts/goose-cli/2026-12-14%2Frun.log)" = '{"cli":1}' ] || failed "goose's CLI log is copied"
[ ! -e "$gl/000001.key.jsonl.zst" ] && [ ! -e "$gl/.prev" ] || failed "older chained goose copies are deleted: $(ls -a "$gl")"
i=2
while [ "$i" -le 12 ]; do
  goose_request "$i"
  trc 2>> "$tmp/tr-err"
  i=$((i + 1))
done
[ ! -s "$tmp/tr-err" ] || failed "goose's renames are warnings: $(cat "$tmp/tr-err")"
! events | grep -q 'goose-llm' || failed "goose's renames are events: $(events)"
r1="$(ls "$gl")"
case "$r1" in requests-*.jsonl) ;; *) failed "goose's requests go in one file: $r1" ;; esac
want="$(i=1; while [ "$i" -le 12 ]; do printf '{"data":"answer %d"}\n' "$i"; i=$((i + 1)); done)"
[ "$(logs show "transcripts/goose-llm/$r1" | grep '^{"data"')" = "$want" ] ||
  failed "each finished goose request is copied once, in order: $(logs show "transcripts/goose-llm/$r1" | grep '^{"data"')"
# Idle, it's compressed, and the next request starts a new file.
touch -d '11 minutes ago' "$gl/$r1"
trc
[ -s "$gl/$r1$zst" ] && [ ! -e "$gl/$r1" ] || failed "an idle goose request file is compressed: $(ls "$gl")"
[ "$(logs show "transcripts/goose-llm/$r1" | grep '^{"data"')" = "$want" ] || failed "compart logs shows compressed goose requests"
[ "$(python3 -I lib/log-read.py cat "$gl/$r1$zst" | grep '^{"data"')" = "$want" ] ||
  failed "log-read cat decodes $zst goose requests"
if [ "$zst" = .zst ]; then
  [ "$(wc -c < "$gl/$r1$zst")" -lt "$(wc -c < "$gs/logs/llm_request.0.jsonl")" ] ||
    failed "compressed goose requests are small: $(du -b "$gl")"
fi
goose_request 13
trc
[ "$(ls "$gl" | wc -l)" -eq 2 ] || failed "a goose request after compression starts a new file: $(ls "$gl")"
touch -d '40 days ago' "$gl"/*
trc
[ -z "$(ls "$gl")" ] || failed "old goose request files are deleted: $(ls "$gl")"
# compart logs: names without how they're stored, exact bytes when
# piped, and control characters made visible on a terminal.
logs list | grep -q ' transcripts/pi/--w--%2Fp1.jsonl$' || failed "compart logs list: $(logs list)"
logs list 'transcripts/goose-cli/*' | grep -q 'run.log$' || failed "compart logs list PATTERN"
printf '{"esc":"\033]52;c;ZXZpbA==\007"}\n' > "$cc/projects/-w/esc.jsonl"
trc
logs show 'transcripts/claude/-w%2Fesc.jsonl' | grep -q "$(printf '\033')" || failed "compart logs show, piped, changes bytes"
python3 -I -c 'import pty, sys; pty.spawn(sys.argv[1:])' env HOME="$thp" bin/compart-logs --dir "$td/logs" show 'transcripts/claude/-w%2Fesc.jsonl' > "$tmp/tty-out"
grep -qF '^[]52;c;ZXZpbA==^G' "$tmp/tty-out" && ! grep -q "$(printf '\033')" "$tmp/tty-out" ||
  failed "compart logs show, on a terminal, shows control characters: $(cat -v "$tmp/tty-out")"
logs show nothing-here > /dev/null 2>&1 && failed "compart logs show took a name that matches nothing"
logs extract "$tmp/extracted" 2> /dev/null || failed "compart logs extract"
[ "$(cat "$tmp/extracted/transcripts/pi/--w--%2Fp1.jsonl")" = "$(printf '{"p":1}\n{"p":2}')" ] ||
  failed "compart logs extract wrote plain text"
logs extract "$tmp/extracted" > /dev/null 2>&1 && failed "compart logs extract replaced a file"
# Days 0 deletes them all.
trc 0
[ ! -e "$tr_out" ] || failed "log-days 0 deletes every copy"
# The agent's own stores can't send us outside the dossier.
rm -rf "$cc/projects"
ln -s "$th" "$cc/projects"
trc 2> "$tmp/tr-err"
[ -z "$(find "$tr_out/claude" -type f)" ] || failed "a symlinked store is followed"
grep -q "claude: its store, projects, is a symlink" "$tmp/tr-err" || failed "a symlinked store is a warning"
rm "$cc/projects"
mkdir -p "$cc/projects/-w"
# follow: copies while its PID lives, then once more; a second one
# waits its turn.
sleep 300 &
p1=$!
sleep 300 &
p2=$!
HOME="$thp" bin/compart-transcripts follow "$td" 30 "$p1" &
f1=$!
HOME="$thp" bin/compart-transcripts follow "$td" 30 "$p2" &
f2=$!
printf '{"f":1}\n' > "$cc/projects/-w/f.jsonl"
mf="$tr_out/claude/-w%2Ff.jsonl"
i=0
while [ ! -s "$mf" ] && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
[ -s "$mf" ] || failed "follow copies a transcript while its session runs"
kill "$p1"
wait "$f1" || failed "follow exits when its PID does"
printf '{"f":2}\n' >> "$cc/projects/-w/f.jsonl"
i=0
while [ "$(wc -l < "$mf")" -lt 2 ] && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done
[ "$(wc -l < "$mf")" -eq 2 ] || failed "a waiting follow takes over"
kill "$p2"
wait "$f2" || failed "the second follow exits when its PID does"
wait "$p1" "$p2" 2> /dev/null || :
HOME="$thp" bin/compart-transcripts copy "$td" x > /dev/null 2>&1 && failed "compart-transcripts took DAYS x"
HOME="$thp" bin/compart-transcripts follow "$td" 30 > /dev/null 2>&1 && failed "compart-transcripts follow took no PID"
# A copy while a follow runs (as when a session exits, or another starts):
# neither repeats what the other copied, so nothing "shrank" later. And
# growth alone doesn't rewrite the saved state.
race="$cc/projects/-w/race.jsonl"
mr="$tr_out/claude/-w%2Frace.jsonl"
# wait_lines N: wait (up to 10 seconds) until race's copy has N lines.
wait_lines() {
  tries=0
  while [ "$(cat "$mr" 2> /dev/null | wc -l)" -lt "$1" ] && [ "$tries" -lt 100 ]; do
    sleep 0.1
    tries=$((tries + 1))
  done
}
sleep 60 &
p1=$!
HOME="$thp" bin/compart-transcripts follow "$td" 30 "$p1" &
f1=$!
echo 1 > "$race"
wait_lines 1
trc
saved="$(stat -c '%i %y' "$tr_out/.state.json")"
echo 2 >> "$race"
wait_lines 2
[ "$(stat -c '%i %y' "$tr_out/.state.json")" = "$saved" ] || failed "a copy's growth alone rewrites the saved state"
# The follow has just made a pass, so this copy gets there first.
echo 3 >> "$race"
trc
echo 4 >> "$race"
wait_lines 4
echo 5 >> "$race"
trc
kill "$p1"
wait "$f1" || failed "follow exits when its PID does, after a copy"
cmp -s "$race" "$mr" || failed "a copy and a follow repeat or miss lines: $(cat "$mr")"
trc 2> "$tmp/tr-err"
[ ! -s "$tmp/tr-err" ] && [ ! -e "$mr.2" ] || failed "a copy during a follow causes a false warning: $(cat "$tmp/tr-err")"
# A copy begun again after its older part aged out: its size no longer
# says how far we got, but nothing repeats.
echo 6 >> "$race"
trc
touch -d '40 days ago' "$mr"
trc
[ ! -e "$mr" ] || failed "an old copy whose source remains is deleted"
echo 7 >> "$race"
trc
trc 2> "$tmp/tr-err"
[ "$(cat "$mr")" = 7 ] && [ ! -s "$tmp/tr-err" ] || failed "a copy begun again repeats lines: $(cat "$mr" "$tmp/tr-err")"

# Alerts: a follow tells you of tampering, and of no room left, while the
# session runs, on its stdout and your desktop (here, a stand-in), once a
# minute at most. A stuck desktop or terminal doesn't stop the copying.
mkdir -p "$tmp/alert-bin"
cat > "$tmp/alert-bin/notify-send" << STUB
#!/bin/sh
printf '%s\\n' "\$@" >> "$tmp/notified"
exec sleep 20
STUB
chmod a+x "$tmp/alert-bin/notify-send"
# wait_for PATTERN FILE: wait (up to 10 seconds) until FILE has PATTERN.
wait_for() {
  tries=0
  while ! grep -q -- "$1" "$2" 2> /dev/null && [ "$tries" -lt 100 ]; do
    sleep 0.1
    tries=$((tries + 1))
  done
  grep -q -- "$1" "$2" 2> /dev/null
}
trc 2> /dev/null
sleep 60 &
p1=$!
mkfifo "$tmp/stuck"
# Open both ways, so it opens now, though nothing reads it; and filled,
# so writing to it blocks.
exec 8<> "$tmp/stuck"
timeout 1 cat /dev/zero >&8 || :
PATH="$tmp/alert-bin:$PATH" HOME="$thp" bin/compart-transcripts follow "$td" 30 "$p1" >&8 2> /dev/null &
f1=$!
echo 1 > "$cc/projects/-w/alert.jsonl"
wait_for 1 "$tr_out/claude/-w%2Falert.jsonl" || failed "follow copies before an alert"
ln -s /nonexistent "$cc/projects/-w/a&b.jsonl"
wait_for 'a%26b.jsonl: is a symlink' "$tmp/notified" || failed "tampering is a desktop alert during the session"
grep -q -- '--urgency=critical' "$tmp/notified" || failed "an alert stays until dismissed"
echo 2 >> "$cc/projects/-w/alert.jsonl"
wait_for 2 "$tr_out/claude/-w%2Falert.jsonl" || failed "a stuck terminal or desktop stops the copying"
ln -s /nonexistent "$cc/projects/-w/second.jsonl"
sleep 5
events | grep -q 'second.jsonl: is a symlink' || failed "a second tampering is an event"
! grep -q 'second.jsonl' "$tmp/notified" || failed "alerts come more than once a minute"
kill "$p1"
wait "$f1" || failed "follow exits though its alerts are stuck"
exec 8>&-
trc 2> "$tmp/tr-err"
grep -q 'second.jsonl: is a symlink' "$tmp/tr-err" || failed "what an alert left out is still a warning after the session"
rm "$cc/projects/-w/a&b.jsonl" "$cc/projects/-w/second.jsonl"
trc 2> /dev/null
sleep 60 &
p1=$!
PATH="$tmp/alert-bin:$PATH" HOME="$thp" COMPART_TRANSCRIPTS_MAX_BYTES=1 bin/compart-transcripts follow "$td" 30 "$p1" > "$tmp/alerted" 2> /dev/null &
f1=$!
echo 3 >> "$cc/projects/-w/alert.jsonl"
wait_for 'transcripts are full (1 bytes)' "$tmp/alerted" || failed "no room left is an alert during the session"
kill "$p1"
wait "$f1" || failed "follow exits after an alert"
trc 2> /dev/null

step "compart (usage and unknown harnesses)"
# As outside a compartment, even when this runs in one.
unset COMPART_KEY
for h in --help -h help; do
  bin/compart "$h" | grep -q '^Usage: compart HARNESS' || failed "compart $h"
done
for h in --help -h help; do
  bin/compart policy "$h" | grep -q '^Usage: compart policy' || failed "compart policy $h"
done
for args in "policy bogus" "policy add env" "policy show x"; do
  # shellcheck disable=SC2086 # $args is meant to split.
  st=0
  bin/compart $args > /dev/null 2>&1 || st=$?
  [ "$st" -eq 2 ] || failed "compart $args exited $st, not 2"
done
for h in --help "policy --help"; do
  # shellcheck disable=SC2086 # "policy --help" is meant to split.
  bin/compart $h | awk 'length > 80 { bad = 1 } END { exit bad }' || failed "compart $h has lines over 80 columns"
done
for args in "" nope -x; do
  # shellcheck disable=SC2086 # "" is meant to give no arguments.
  bin/compart $args > /dev/null 2>&1 && failed "compart ran with arguments '$args'"
done


step "git hooks (lib/git-hook-passthrough)"
# Builds the hooks directory install.sh installs, in a scratch repo
# with its own global config, and checks that the site's hook runs for
# every repository (and can stop a commit), and the repository's own
# hooks run only once you've approved them.
(
  set -e
  mkdir -p "$tmp/hooks" "$tmp/site/git-hooks"
  for h in pre-commit commit-msg; do
    ln -s "$SCRIPT_DIR/lib/git-hook-passthrough" "$tmp/hooks/$h"
  done
  printf '#!/bin/sh\n! grep -q bad "$1"\n' > "$tmp/site/git-hooks/commit-msg"
  chmod 755 "$tmp/site/git-hooks/commit-msg"
  GIT_CONFIG_GLOBAL="$tmp/gitconfig"
  GIT_CONFIG_NOSYSTEM=1
  COMPART_SITE_DIR="$tmp/site"
  XDG_CONFIG_HOME="$tmp/xdg"
  export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM COMPART_SITE_DIR XDG_CONFIG_HOME
  git config --global user.name Test
  git config --global user.email test@example.com
  git config --global core.hooksPath "$tmp/hooks"
  git init -q "$tmp/repo"
  cd "$tmp/repo"
  echo a > f
  git add f
  if git commit -q -m 'A bad message.' 2> /dev/null; then
    echo "FAILED: the site's commit-msg hook didn't stop a commit" >&2
    exit 1
  fi
  git commit -q -m 'Add f.'
  printf '#!/bin/sh\ntouch ran-pre-commit\n' > .git/hooks/pre-commit
  printf '#!/bin/sh\ntouch ran-commit-msg\n' > .git/hooks/commit-msg
  chmod +x .git/hooks/pre-commit .git/hooks/commit-msg
  # Unapproved, the repository's own hooks don't run.
  echo b >> f
  git commit -q -am 'Change f.' 2> "$tmp/hook-err"
  if [ -e ran-pre-commit ] || [ -e ran-commit-msg ]; then
    echo "FAILED: the repository's unapproved hooks ran" >&2
    exit 1
  fi
  grep -q "haven't approved it" "$tmp/hook-err" ||
    { echo "FAILED: no notice of a skipped hook" >&2; exit 1; }
  # Approved, they do.
  mkdir -p "$XDG_CONFIG_HOME/compart"
  sha256sum "$(pwd -P)/.git/hooks/pre-commit" "$(pwd -P)/.git/hooks/commit-msg" \
    > "$XDG_CONFIG_HOME/compart/approved-git-hooks"
  echo c >> f
  git commit -q -am 'Change f again.'
  if [ ! -e ran-pre-commit ] || [ ! -e ran-commit-msg ]; then
    echo "FAILED: the repository's approved hooks didn't run" >&2
    exit 1
  fi
  # Changed, a hook needs a new approval.
  rm ran-pre-commit
  printf '#!/bin/sh\ntouch ran-pre-commit\n# changed\n' > .git/hooks/pre-commit
  echo d >> f
  git commit -q -am 'Change f once more.' 2> /dev/null
  if [ -e ran-pre-commit ]; then
    echo "FAILED: a changed hook ran without a new approval" >&2
    exit 1
  fi
) || failed "$step_name"

step "git safety settings (tests/test_git_safety_env.sh)"
tests/test_git_safety_env.sh || failed "$step_name"

step "compart stands on its own"
# compart is for anyone, so nothing here may depend on (or mention) the
# project it came from, or one site's setup; that goes in a site's
# files (see harnesses/README.md). history/ is exempt: it's the design
# notes from when compart was part of that project, as written. So is
# research/: its survey compares that project and compart with others.
# So is nono/: a nested clone of another project's sandbox tool, kept
# (gitignored) only so the research can cite its files; it's not
# compart's code. .tmp/ holds this script's test files, whose paths may
# name the site. So do the gitignored ","-prefixed files that people
# keep here as scratch (a captured log, say). The pattern is split, so
# it doesn't match itself.
if grep -r -n -I --exclude-dir=.git --exclude-dir=.tmp --exclude-dir=history --exclude-dir=research --exclude-dir=nono --exclude=',*' --exclude-dir=',*' -E 'bulk''head|BULK''HEAD|vm''-setup|secrets''-client|infer''-|the M''ac\b|host''-setup|config''\.sh|anon''-access|goose''-gui|vm''-speech|goose''\.md\b' . > "$tmp/outside"; then
  cat "$tmp/outside" >&2
  failed "these lines are about one site, not compart"
fi

step "no false alarms for nono's Claude Code hook"
# nono's plugin (nono-hook-bash.sh) tells the agent its command hit a
# sandbox block whenever a command's output matches this pattern, even
# when the match is just text in a file it printed. So we break these
# words up: in Markdown, with an entity (e.g., "Land&#108;ock"), which
# renders as the word; elsewhere, by rewording. The pattern is split
# here too, so printing this file doesn't match it.
hook_words='operation not permit''ted|permission den''ied|EP''ERM|EAC''CES|sand''box.*den''ied|land''lock'
if git grep -n -I -i -E "$hook_words" -- . > "$tmp/hook-words"; then
  sed 's/^\([^:]*:[0-9]*\):.*/\1/' "$tmp/hook-words" >&2
  failed "these lines would set off nono's hook; break the word up (see ci.sh)"
fi

echo
report_end "$fail"
