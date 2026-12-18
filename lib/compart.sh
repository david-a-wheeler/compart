# compart.sh: what compart's commands share. Each sources it first:
#   . "$(dirname "$(readlink -f "$0")")/../lib/compart.sh"
# shellcheck shell=sh

# Where compart's commands and data are: lib/ is beside bin/.
bin="$(dirname "$(readlink -f "$0")")"
lib="$(dirname "$bin")/lib"
# The name messages start with; a command may set its own.
me="${0##*/}"

say() {
  echo "$me: $*" >&2
}
die() {
  say "$*"
  exit 1
}

# ask QUESTION: ask QUESTION on the terminal; true only for yes. With no
# terminal, the answer is no.
ask() {
  printf '%s: %s [y/N] ' "$me" "$1" >&2
  ask_answer=""
  read -r ask_answer 2> /dev/null < /dev/tty || echo >&2
  case "$ask_answer" in
    y | Y | yes | YES | Yes) return 0 ;;
  esac
  return 1
}

# rotate_log FILE: once FILE passes 1 MB, keep it as FILE.1 and start a
# new one.
rotate_log() {
  [ ! -f "$1" ] || [ "$(wc -c < "$1")" -le 1000000 ] || mv -f "$1" "$1.1"
}

# review_verdict REPORT: print a log review's first non-blank line,
# without spaces: NOTHING if the reviewer found nothing worth your
# attention (see compart-log-review). Anything else means look.
review_verdict() {
  sed -n '/[^[:space:]]/{s/[[:space:]]//g;p;q;}' "$1"
}

# review_tell REPORT: tell you, on stderr, what log review REPORT (in a
# dossier's logs/reviews/) found, in brief, and how to see the rest.
review_tell() {
  rt_name="${1##*/}"
  if [ "$(review_verdict "$1")" = NOTHING ]; then
    say "the log review of ${rt_name%.md} found nothing that needs your attention:"
  else
    say "the log review of ${rt_name%.md} found something to look at:"
  fi
  python3 -I "$lib/log-read.py" "${1%/reviews/*}" summary "reviews/$rt_name" || :
  say "run compart log-results to see the full report."
}

# realdir DIR: print DIR's real path, as "cd DIR && pwd -P" does, but
# with a leading "//" as "/". POSIX lets a system give a leading "//"
# its own meaning, so some shells (e.g., bash) keep it, though on Linux
# it means "/"; kept, it would give a directory a second key, and so a
# second dossier. Fails if there's no DIR.
realdir() {
  rd_path="$(cd "$1" && pwd -P)" || return 1
  case "$rd_path" in //*) rd_path="/${rd_path#"${rd_path%%[!/]*}"}" ;; esac
  printf '%s\n' "$rd_path"
}

# under PATH TOP: whether PATH is TOP or inside it.
under() {
  case "$1/" in "${2%/}"/*) return 0 ;; esac
  return 1
}

# read_paths: read lib/compartment-paths, setting $paths to its
# "KIND PATH" lines, with "~/" and "$XDG_RUNTIME_DIR/" expanded (a line
# using an unset XDG_RUNTIME_DIR is left out), and $covered to just the
# paths. Fails, saying why, on a path it can't expand.
read_paths() {
  paths=""
  covered=""
  while read -r rp_kind rp_path; do
    case "$rp_kind" in '' | '#'*) continue ;; esac
    # These patterns are the data file's literal text, not expansions.
    # shellcheck disable=SC2088,SC2016
    case "$rp_path" in
      '~/'*) rp_path="$HOME/${rp_path#'~/'}" ;;
      '$XDG_RUNTIME_DIR/'*)
        [ -n "${XDG_RUNTIME_DIR:-}" ] || continue
        rp_path="$XDG_RUNTIME_DIR/${rp_path#'$XDG_RUNTIME_DIR/'}"
        ;;
      /*) ;;
      *)
        say "$lib/compartment-paths: bad path: $rp_path"
        return 1
        ;;
    esac
    paths="$paths$rp_kind $rp_path
"
    covered="$covered$rp_path
"
  done < "$lib/compartment-paths"
}

# is_covered PATH: whether compartment-paths (read by read_paths) says
# what PATH, or a directory it's in, is.
is_covered() {
  while IFS= read -r ic_path; do
    [ -z "$ic_path" ] || ! under "$1" "$ic_path" || return 0
  done << EOF
$covered
EOF
  return 1
}
