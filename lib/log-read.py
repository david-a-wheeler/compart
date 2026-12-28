#!/usr/bin/env python3
"""Show what's recorded in a dossier's logs/ as plain text, however
it's stored (plain, gzip, or zstd; see transcript-copy.py).

Usage: log-read.py LOGS list [PATTERN]
       log-read.py LOGS show NAME...
       log-read.py LOGS extract DIR
       log-read.py LOGS summary NAME
       log-read.py LOGS span
       log-read.py --cat FILE...

compart-logs runs this outside every sandbox. A log's NAME is its path
under LOGS without the storage's suffixes (".gz" and ".zst"), so how we store a log can change without
changing its name. NAME and PATTERN may be shell patterns.

"list" prints each log's stored size, last change, and name, newest
first. "show" prints each log, in name order. These logs hold bytes an
agent chose, so if stdout is a terminal, "show" makes control
characters (which could make a terminal set your clipboard, for
example) and invisible format characters (e.g., bidirectional
overrides) visible; piped or redirected, it writes the logs' exact
bytes. "extract" writes each log, as plain text, into DIR under its
name, refusing to replace a file there; copy DIR anywhere (e.g., to
another machine, for a record no one on this one can change).
"summary" prints a log review's summary (see compart-log-review): the
lines after its verdict (its first non-blank line), up to the next
blank line, at most 5, indented, each cut to 300 characters, and
always with those characters visible, since it's for compart's
messages.
"span" prints, for compart-log-review, how much there is to review:
the logs' stored size and the dates (from their last changes) of the
oldest and newest, leaving out log reviews.
"--cat" writes each named FILE's decoded bytes to stdout (for compart's
decoy check), skipping files that can't be read or decoded.
"""

import fnmatch
import gzip
import os
import sys
import time
import unicodedata

try:
    from compression import zstd
except ImportError:
    zstd = None
    DECODE_ERRORS = (OSError, EOFError, gzip.BadGzipFile)
else:
    DECODE_ERRORS = (OSError, EOFError, gzip.BadGzipFile, zstd.ZstdError)


def display(rel):
    """The name we show for a stored file at REL."""
    head, base = os.path.split(rel)
    for ext in (".zst", ".gz"):
        if base.endswith(ext):
            base = base[: -len(ext)]
    return os.path.join(head, base)


def catalog(logs):
    """Map each log's name to its stored path."""
    names = {}
    for top, dirs, files in os.walk(logs):
        dirs[:] = sorted(d for d in dirs if not d.startswith("."))
        for f in files:
            if f.startswith(".") or f.endswith((".lock", ".new")):
                continue
            path = os.path.join(top, f)
            name = display(os.path.relpath(path, logs))
            # After a crash while compressing, both forms may be there;
            # they hold the same, so either will do.
            names.setdefault(name, path)
    return names


def decode(path):
    """PATH's contents, decompressed."""
    if path.endswith(".zst") and zstd is None:
        sys.exit(f"compart logs: {path} needs Python 3.14 or later (or zstd -d) to read.")
    opener = {".gz": gzip.open, ".zst": getattr(zstd, "open", None)}.get(os.path.splitext(path)[1], open)
    with opener(path, "rb") as f:
        return f.read()


def visible(data):
    """DATA as text whose control and format characters are visible."""
    out = []
    for c in data.decode("utf-8", "backslashreplace"):
        o = ord(c)
        if c in "\n\t":
            out.append(c)
        elif o < 32:
            out.append("^" + chr(o + 64))
        elif o == 127:
            out.append("^?")
        elif unicodedata.category(c) in ("Cc", "Cf"):
            out.append(f"\\u{o:04x}")
        else:
            out.append(c)
    return "".join(out)


def matching(names, args):
    """The names ARGS (names or patterns) give, in order; exits if one
    matches nothing."""
    chosen = []
    for a in args:
        found = sorted(n for n in names if fnmatch.fnmatchcase(n, a))
        if not found:
            sys.exit(f"compart logs: no log matches {a} (see compart logs list).")
        chosen.extend(n for n in found if n not in chosen)
    return chosen


def main(argv):
    if len(argv) >= 3 and argv[1] == "--cat":
        for p in argv[2:]:
            if zstd is None and p.endswith(".zst"):
                continue
            try:
                sys.stdout.buffer.write(decode(p))
            except DECODE_ERRORS:
                pass
        return 0
    if len(argv) < 3:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    logs, cmd, args = argv[1], argv[2], argv[3:]
    names = catalog(logs)
    if cmd == "list" and len(args) <= 1:
        rows = []
        for n, p in names.items():
            if not args or fnmatch.fnmatchcase(n, args[0]):
                st = os.lstat(p)
                rows.append((st.st_mtime, st.st_size, n))
        for mtime, size, n in sorted(rows, reverse=True):
            when = time.strftime("%Y-%m-%d %H:%M", time.localtime(mtime))
            print(f"{size:>10}  {when}  {n}")
    elif cmd == "show" and args:
        tty = sys.stdout.isatty()
        for n in matching(names, args):
            data = decode(names[n])
            if tty:
                sys.stdout.write(visible(data))
                sys.stdout.flush()
            else:
                sys.stdout.buffer.write(data)
    elif cmd == "summary" and len(args) == 1:
        lines = decode(names[matching(names, args)[0]]).split(b"\n")
        while lines and not lines[0].strip():
            lines.pop(0)
        lines = lines[1:]
        while lines and not lines[0].strip():
            lines.pop(0)
        for line in lines[:5]:
            if not line.strip():
                break
            print("  " + visible(line[:1200]).strip()[:300], file=sys.stderr)
    elif cmd == "span" and not args:
        st = [os.lstat(p) for n, p in names.items() if not n.startswith("reviews/")]
        if not st:
            print("no logs")
            return 0
        day = lambda t: time.strftime("%Y-%m-%d", time.localtime(t))
        kib = (sum(s.st_size for s in st) + 1023) // 1024
        first, last = min(s.st_mtime for s in st), max(s.st_mtime for s in st)
        print(f"{kib:,} KiB of logs, from about {day(first)} to {day(last)}")
    elif cmd == "extract" and len(args) == 1:
        os.makedirs(args[0], mode=0o700, exist_ok=True)
        for n in sorted(names):
            target = os.path.join(args[0], n)
            os.makedirs(os.path.dirname(target), mode=0o700, exist_ok=True)
            try:
                fd = os.open(target, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
            except FileExistsError:
                sys.exit(f"compart logs: {target} already exists; not replacing it.")
            with os.fdopen(fd, "wb") as f:
                f.write(decode(names[n]))
            st = os.lstat(names[n])
            os.utime(target, ns=(st.st_atime_ns, st.st_mtime_ns))
        print(f"compart logs: wrote {len(names)} logs to {args[0]}.", file=sys.stderr)
    else:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
