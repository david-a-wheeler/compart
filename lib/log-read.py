#!/usr/bin/env python3
"""Show what's recorded in a dossier's logs/ as plain text, however
it's stored (plain, gzip, or chained zstd; see transcript-copy.py).

Usage: log-read.py LOGS list [PATTERN]
       log-read.py LOGS show NAME...
       log-read.py LOGS extract DIR
       log-read.py LOGS summary NAME
       log-read.py LOGS span

compart-logs runs this outside every sandbox. A log's NAME is its path
under LOGS without the storage's suffixes (".gz", ".zst", and a
rotating store's ".key"), so how we store a log can change without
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
"""

import fnmatch
import gzip
import os
import re
import sys
import time
import unicodedata

try:
    from compression import zstd
except ImportError:
    zstd = None

SEQ = re.compile(r"(\d+)(\.key)?\.jsonl\.zst")


def display(rel):
    """The name we show for a stored file at REL."""
    head, base = os.path.split(rel)
    if base.endswith(".zst"):
        base = base[: -len(".zst")].replace(".key.", ".", 1)
    elif base.endswith(".gz"):
        base = base[: -len(".gz")]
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


def decode(path, cache):
    """PATH's contents, decompressed. CACHE maps a path to its contents,
    for the chain of zstd copies, each of which needs the one before."""
    if path in cache:
        return cache[path]
    if path.endswith(".gz"):
        with gzip.open(path, "rb") as f:
            return f.read()
    if not path.endswith(".zst"):
        with open(path, "rb") as f:
            return f.read()
    if zstd is None:
        sys.exit(f"compart logs: {path} needs Python 3.14 or later (or zstd -d --patch-from=PREVIOUS) to read.")
    # The chain back to its keyframe, then forward.
    chain = []
    d = os.path.dirname(path)
    p = path
    while True:
        chain.append(p)
        m = SEQ.fullmatch(os.path.basename(p))
        if not m:
            sys.exit(f"compart logs: {p}: not a name I know.")
        if m.group(2) or p in cache:
            break
        seq = int(m.group(1)) - 1
        for cand in (f"{seq:06d}.jsonl.zst", f"{seq:06d}.key.jsonl.zst"):
            if os.path.exists(os.path.join(d, cand)):
                p = os.path.join(d, cand)
                break
        else:
            sys.exit(f"compart logs: {path} needs {seq:06d}, which is gone.")
    prev = None
    for p in reversed(chain):
        if p in cache:
            prev = cache[p]
            continue
        with open(p, "rb") as f:
            data = f.read()
        if prev is None:
            prev = zstd.decompress(data)
        else:
            prev = zstd.decompress(data, zstd_dict=zstd.ZstdDict(prev, is_raw=True).as_prefix)
    # Keep only the newest, which the next in a chain needs.
    cache.clear()
    cache[path] = prev
    return prev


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
    if len(argv) < 3:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    logs, cmd, args = argv[1], argv[2], argv[3:]
    names = catalog(logs)
    cache = {}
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
            data = decode(names[n], cache)
            if tty:
                sys.stdout.write(visible(data))
                sys.stdout.flush()
            else:
                sys.stdout.buffer.write(data)
    elif cmd == "summary" and len(args) == 1:
        lines = decode(names[matching(names, args)[0]], cache).split(b"\n")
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
                f.write(decode(names[n], cache))
            st = os.lstat(names[n])
            os.utime(target, ns=(st.st_atime_ns, st.st_mtime_ns))
        print(f"compart logs: wrote {len(names)} logs to {args[0]}.", file=sys.stderr)
    else:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
