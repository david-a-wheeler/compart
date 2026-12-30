# compart.sh: what compart's commands share. Each sources it first:
#   . "$(dirname "$(readlink -f "$0")")/../lib/compart.sh"
# shellcheck shell=sh

# Where compart's commands and data are: lib/ is beside bin/.
bin="$(dirname "$(readlink -f "$0")")"
lib="$(dirname "$bin")/lib"
# Your site's own additions (see harnesses/README.md).
# shellcheck disable=SC2034 # The commands that source this file use it.
site="${COMPART_SITE_DIR:-/usr/local/etc/compart}"
# The name messages start with; a command may set its own.
me="${0##*/}"

say() {
  echo "$me: $*" >&2
}
die() {
  say "$*"
  exit 1
}

# usage_from_comments END: print this script's usage: its comment lines
# from the "# Usage:" header to the line matching END, with the leading
# "# " (or "#") stripped. A command's usage and help call it with the
# END pattern that ends its header.
usage_from_comments() {
  sed -n "/^# Usage:/,/$1/s/^# \{0,1\}//p" "$0"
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

# rotate_log FILE: once FILE passes 1 MB, set it aside as FILE.STAMP
# (its date and time, UTC) and start a new one. We rename it, not
# compress it, since a process may still be writing it (e.g., another
# session's nono), and keeps writing to it under its new name.
# age_logs removes it in time.
rotate_log() {
  [ ! -f "$1" ] || [ "$(wc -c < "$1")" -le 1000000 ] || mv -f "$1" "$1.$(date -u +%Y%m%dT%H%M%SZ)"
}

# age_logs LOGS DAYS: delete the logs in LOGS that rotate_log set aside
# and that haven't been written for DAYS days, and then the oldest
# past 100 MB of each log's, so an agent that makes a log grow can't
# fill your disk.
age_logs() {
  if [ "$2" -eq 0 ]; then
    rm -f "$1"/*.log.*
  else
    find "$1" -maxdepth 1 -type f -name '*.log.*' -mmin +$(($2 * 1440)) -exec rm -f {} +
  fi
  for al_log in "$1"/*.log; do
    al_total=0
    for al_f in "$al_log".*; do
      [ ! -f "$al_f" ] || al_total=$((al_total + $(wc -c < "$al_f")))
    done
    # Oldest first: a STAMP sorts by time (and the older FILE.1, first).
    for al_f in "$al_log".*; do
      [ "$al_total" -gt 100000000 ] || break
      [ -f "$al_f" ] || continue
      al_total=$((al_total - $(wc -c < "$al_f")))
      rm -f "$al_f"
    done
  done
}

# newest_review LOGS: print the name of the newest log review in
# LOGS/reviews/ (STAMP.md), or nothing if there's none.
newest_review() {
  nr_name=""
  for nr_f in "$1"/reviews/*.md; do
    [ ! -f "$nr_f" ] || nr_name="${nr_f##*/}"
  done
  printf '%s' "$nr_name"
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
  python3 -I "$lib/log-read.py" summary "${1%/reviews/*}" "reviews/$rt_name" || :
  say "run compart logs report to see the full report."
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

# path_key PATH: PATH as a name inside a dossier: without the leading
# "/", with each "/" as "%" (compartments.md, "Workspaces and their
# dossiers"). A workspace's key, and the compartment's private copy of
# a path (compart-enter, compart-transcripts, and the harnesses' state
# path), use it, so a path always gets the same name.
path_key() {
  printf '%s' "${1#/}" | tr '/' '%'
}

# compartment_shm KEY DOSSIER: print the workspace's RAM-backed /dev/shm
# directory, /dev/shm/KEY, and link DOSSIER/shm to it so "compart
# dossier" leads there. Create /dev/shm/KEY (user-only, mode 700) if
# missing, and never touch what's already in it, since a compartment's
# files can be there before it starts. /dev/shm is world-writable on
# many systems, so another user could pre-create /dev/shm/KEY, or a
# symlink there pointing at someone's files, to read or redirect what a
# compartment writes: a tempdir attack. So require an existing
# /dev/shm/KEY to be a real directory we own at mode 700, and check the
# same after creating it, dying rather than use anything else.
compartment_shm() {
  cs_shm="/dev/shm/$1"
  if [ -e "$cs_shm" ] || [ -L "$cs_shm" ]; then
    cs_shm_usable "$cs_shm" ||
      die "$cs_shm exists but isn't a directory we own at mode 700; not using it (remove it, or look for an attack)."
  else
    mkdir -m 700 "$cs_shm" || die "couldn't create $cs_shm."
    cs_shm_usable "$cs_shm" ||
      die "$cs_shm isn't a directory we own at mode 700 after creating it; not using it."
  fi
  # The dossier's link, when there's a dossier to hold it: make it if
  # it's missing or points elsewhere, and leave any real file alone.
  if [ -d "$2" ]; then
    if [ -L "$2/shm" ]; then
      [ "$(readlink "$2/shm")" = "$cs_shm" ] || { rm -f "$2/shm"; ln -s "$cs_shm" "$2/shm"; }
    elif [ ! -e "$2/shm" ]; then
      ln -s "$cs_shm" "$2/shm"
    fi
  fi
  printf '%s\n' "$cs_shm"
}

# cs_shm_usable DIR: whether DIR is a real directory (not a symlink) we
# own at mode 700, so it's safe to use as a compartment's /dev/shm.
# stat's %u is the owner's uid and %a the octal mode ("700", no leading
# zero), as compartment-test.sh already relies on.
cs_shm_usable() {
  [ -d "$1" ] && [ ! -L "$1" ] && [ "$(stat -c '%u %a' "$1")" = "$(id -u) 700" ]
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

# check_port NAME P, check_profile NAME P: die, naming NAME (e.g., a
# policy file), unless P is a port number (no leading zeros), or a nono
# profile's name (letters, digits, and "._/-", not starting with "-",
# so it's safe to pass to nono and to split on spaces).
check_port() {
  case "$2" in
    '' | *[!0-9]* | 0*) die "$1: not a port number: $2" ;;
  esac
  [ "$2" -le 65535 ] || die "$1: not a port number (1-65535): $2"
}
check_profile() {
  case "$2" in
    '' | -* | *[!A-Za-z0-9._/-]*) die "$1: not a nono profile's name: $2" ;;
  esac
}

# check_number NAME VALUE: die, naming NAME (e.g., "PID"), unless VALUE
# is a plain number (one or more digits).
check_number() {
  case "$2" in '' | *[!0-9]*) die "$1 isn't a number: $2" ;; esac
}
