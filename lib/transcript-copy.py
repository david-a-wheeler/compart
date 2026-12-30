#!/usr/bin/env python3
"""Copy a compartment's harness transcripts and logs into its dossier,
where no agent can change or remove them.

Usage: transcript-copy.py copy|follow=PID DEST DAYS [NAME COPY REL PATTERN OPTIONS]...

compart-transcripts runs this outside every sandbox; see compartments.md,
"Transcripts and logs". DEST is the dossier's logs/transcripts, and DAYS
is at least 1. Each NAME COPY REL PATTERN OPTIONS is a store (see
lib/transcript-stores): COPY is the compartment's own copy of a private
directory (in the dossier's state/), REL is the store's path inside it
("" for COPY itself), PATTERN says which files to copy, and OPTIONS is
"-" or a comma-separated list of "flat" (not in subdirectories) and
"rotating" (see below). The agent controls everything under COPY, so we
open every path through directory file descriptors with O_NOFOLLOW, and
copy only regular files with one link (a hard link could be one of your
files).

"copy" makes one pass; "follow=PID" makes one every few seconds until
process PID (the compart that started it) exits, then a last one, and
alerts you meanwhile of what "copy" would warn of (see class Alerts). Only
one follow runs per dossier at a time; another waits, taking over when
it ends, unless its own PID exits first. A pass:

- appends what each source file gained to its copy in DEST/NAME/, named
  by the file's path under the store (percent-encoded, so "/" can't
  appear). Copies only grow.
- starts a new copy (FILE.2, FILE.3, ...), from byte 0, if a source
  file shrank, was replaced (a new inode), or no longer ends with the
  last 4 KB we copied (rewritten in place). Its old copy stays. Changes
  further back don't matter: we already have what was there. So an
  agent can corrupt the record (forge entries), but can't remove
  anything we've copied, nor hide entries it adds once we've seen them.
  What it writes and removes between two passes, we miss.
- in a rotating store (e.g., goose's last 10 LLM requests, renamed
  .0 to .9 as each new one arrives), copies each finished file once,
  however it's renamed: we track files by inode, mtime, and size, not
  path. It appends each to requests-TIME.jsonl, and starts a new one
  once that's compressed (below).
- notes what no harness does, and which may hide what an agent did:
  each of these, and a path in a store that's a symlink, unreadable, a
  regular file with another hard link, or a file it'd copy that isn't
  a regular file (later entries there aren't copied). It records each
  in DEST/events-DATE.log (once, while it lasts), as well as a deleted
  source (harnesses delete sessions; not in a rotating store, which
  deletes as it goes), and "copy" warns you on stderr of those not
  warned of yet.
- gzips each copy that hasn't grown in a day (FILE.gz, keeping its
  mtime), and each day's event log once the day's over. A gzipped copy
  that grows again gets a new gzip member appended, which every gzip
  reader treats as one stream. A rotating store's file is compressed
  once it hasn't grown in ROT_IDLE seconds, with zstd's long window
  (FILE.zst; Python 3.14 or later, else gzip): each request repeats
  the conversation before it, so that makes it tiny.
- deletes copies and event logs that gained nothing in DAYS days.
- stops copying once DEST holds COMPART_TRANSCRIPTS_MAX_BYTES (default
  1 GB), saying so on stderr and in the event log, so an agent that
  shrinks a file over and over can't fill your disk. It resumes, where
  each file left off, once aging frees space.

We keep each source's progress in DEST/.state.json. "copy" and "follow"
overlap (e.g., as each session exits), so every pass takes .lock, loads
that state, and saves what the next pass needs before it lets go:
nothing is remembered only in a process. To spare the drive, we don't
save the state when a plain copy just grew: its size says how far we
got, so loading reads that instead. We save a new copy's entry before
we write the copy, so there's always an entry to update. compart-logs
(via log-read.py) reads all of these as plain text.
"""

import base64
import datetime
import fcntl
import fnmatch
import gzip
import hashlib
import html
import json
import os
import re
import select
import stat
import subprocess
import sys
import threading
import time
from typing import NamedTuple
from urllib.parse import quote

try:
    from compression import zstd
except ImportError:
    zstd = None
else:
    _P = zstd.CompressionParameter
    ZSTD_LONG = {_P.compression_level: 15, _P.window_log: 27, _P.enable_long_distance_matching: 1}

CHUNK = 1 << 20
TAIL = 4096
MAX_DEPTH = 12
MAX_FILES = 20000
INTERVAL = 2
NAME_MAX = 200
IDLE = 86400
ROT_IDLE = 600
ALERT_INTERVAL = 60
ALERT_LINES = 5
EVENTS = re.compile(r"events-(\d{4}-\d{2}-\d{2})\.log")
OLD_CHAIN = re.compile(r"\d{6}(\.key)?\.jsonl\.(zst|gz)")


class Store(NamedTuple):
    name: str
    copy: str
    rel: str
    pattern: str
    flat: bool
    rotating: bool


def now_utc():
    return datetime.datetime.now(datetime.timezone.utc)


def today():
    return now_utc().strftime("%Y-%m-%d")


class Pass:
    """One pass over every store. Make it, and run it, holding .lock."""

    def __init__(self, dest, days, stores, budget):
        self.dest = dest
        self.days = days
        self.stores = stores
        self.budget = budget
        self.state_path = os.path.join(dest, ".state.json")
        try:
            with open(self.state_path, encoding="ascii") as f:
                self.state = json.load(f)
        except FileNotFoundError:
            self.state = {"files": {}, "full": False}
        # A plain copy that grew since the state was saved: its size says
        # how far we got (see append, which saves when it wouldn't).
        for key, e in self.state["files"].items():
            if e.get("gz") or e.get("gone"):
                continue
            try:
                with open(mirror(self.dest, key, e), "rb") as f:
                    size = os.fstat(f.fileno()).st_size
                    if size > e["off"]:
                        e["off"] = size
                        set_tail(e, os.pread(f.fileno(), TAIL, max(0, size - TAIL)))
            except FileNotFoundError:
                continue
        self.dirty = False
        self.tampered_now = set()
        self.reported = []
        # What this pass found that you should hear of now.
        self.alarms = []

    def event(self, message):
        t = now_utc()
        line = f"{t.strftime('%Y-%m-%dT%H:%M:%SZ')} {message}\n"
        path = os.path.join(self.dest, f"events-{t.strftime('%Y-%m-%d')}.log")
        with open(path, "a", encoding="ascii", opener=private) as f:
            f.write(line)

    def warn(self, key, why):
        """Record WHY about KEY, and say it now and at the next "copy"."""
        self.event(f"{key}: {why}")
        self.alarms.append(f"{key}: {why}")
        self.state.setdefault("unreported", []).append(f"{key}: {why}")
        self.dirty = True

    def tamper(self, key, why):
        """KEY is as no harness leaves it (WHY), which hides what follows."""
        self.tampered_now.add(key)
        tampered = self.state.setdefault("tampered", {})
        if tampered.get(key) != why:
            tampered[key] = why
            self.warn(key, why)

    def full(self):
        """There's no room left; say so once."""
        if not self.state["full"]:
            self.state["full"] = True
            self.dirty = True
            why = f"transcripts are full ({cap()} bytes); copying nothing more until older ones age out"
            self.event(why)
            self.alarms.append(why)

    def save(self):
        tmp = self.state_path + ".new"
        with open(tmp, "w", encoding="ascii", opener=private) as f:
            json.dump(self.state, f)
        os.replace(tmp, self.state_path)
        self.dirty = False

    def run(self, report):
        self.budget -= tree_size(self.dest)
        if self.budget > 0 and self.state["full"]:
            self.state["full"] = False
            self.dirty = True
        for s in self.stores:
            self.copy_store(s)
        self.age_out()
        self.compress_idle()
        if report and self.state.get("unreported"):
            self.reported = self.state["unreported"]
            self.state["unreported"] = []
            self.dirty = True
        if self.dirty:
            self.save()

    def copy_store(self, s):
        os.makedirs(os.path.join(self.dest, s.name), mode=0o700, exist_ok=True)
        seen = set()
        complete = True
        fd = open_dir(s.copy, None)
        for part in s.rel.split("/") if s.rel else []:
            if fd is None:
                break
            sub = None
            try:
                st = os.stat(part, dir_fd=fd, follow_symlinks=False)
                if stat.S_ISLNK(st.st_mode):
                    self.tamper(s.name, f"its store, {s.rel}, is a symlink")
                elif (sub := open_dir(part, fd)) is None:
                    self.tamper(s.name, f"its store, {s.rel}, can't be read")
            except FileNotFoundError:
                pass
            except PermissionError:
                self.tamper(s.name, f"its store, {s.rel}, can't be read")
            os.close(fd)
            fd = sub
        if s.name in self.tampered_now:
            complete = False
        elif fd is not None:
            complete = self.walk(s, fd, b"", 0, seen)
        # Said once, not at every pass, while it lasts.
        partial = self.state.setdefault("partial", [])
        if not complete:
            if s.name not in partial:
                partial.append(s.name)
                self.dirty = True
                self.event(f"{s.name}: unreadable, over {MAX_FILES} files, or nested over {MAX_DEPTH} deep; copying what I can")
            return
        if s.name in partial:
            partial.remove(s.name)
            self.dirty = True
        tampered = self.state.setdefault("tampered", {})
        for key in [k for k in tampered if (k == s.name or k.startswith(s.name + "/")) and k not in self.tampered_now]:
            del tampered[key]
            self.dirty = True
            self.event(f"{key}: looks as a harness leaves it again")
        if s.rotating:
            # Forget files rotated away, so a new file reusing an inode is new.
            rot = self.state.setdefault("rot", {}).setdefault(s.name, {})
            for ident in [i for i in rot if i not in seen]:
                del rot[ident]
                self.dirty = True
            return
        for key, e in self.state["files"].items():
            if e["store"] == s.name and key not in seen and not e.get("gone"):
                self.event(f"{key}: source deleted")
                e["gone"] = True
                self.dirty = True

    def walk(self, s, dfd, prefix, depth, seen):
        """Copy each file S's pattern matches under directory DFD (which we
        close); return False if we stopped at a limit."""
        complete = True
        try:
            try:
                entries = sorted(os.fsencode(e.name) for e in os.scandir(dfd))
            except OSError:
                return False
            for n in entries:
                key = f"{s.name}/{flat(prefix + n)}"
                matches = fnmatch.fnmatchcase(os.fsdecode(n), s.pattern)
                try:
                    st = os.stat(n, dir_fd=dfd, follow_symlinks=False)
                except PermissionError:
                    self.tamper(key, "can't be examined")
                    complete = False
                    continue
                except OSError:
                    continue
                if stat.S_ISLNK(st.st_mode):
                    # In a flat store, only what we'd copy is ours to judge.
                    if matches or not s.flat:
                        # Not "deleted": what's written through it is hidden.
                        seen.add(key)
                        self.tamper(key, "is a symlink, so what's written through it isn't copied")
                elif stat.S_ISDIR(st.st_mode):
                    if s.flat:
                        continue
                    if depth >= MAX_DEPTH:
                        complete = False
                        continue
                    sub = open_dir(n, dfd)
                    if sub is None:
                        self.tamper(key, "is a directory that can't be read")
                        complete = False
                    else:
                        complete &= self.walk(s, sub, prefix + n + b"/", depth + 1, seen)
                elif matches:
                    if len(seen) >= MAX_FILES:
                        return False
                    if not stat.S_ISREG(st.st_mode):
                        seen.add(key)
                        self.tamper(key, "isn't a regular file")
                    else:
                        self.copy_file(s, key, n, dfd, seen)
        finally:
            os.close(dfd)
        return complete

    def copy_file(self, s, key, n, dfd, seen):
        try:
            fd = os.open(n, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=dfd)
        except PermissionError:
            seen.add(key)
            self.tamper(key, "can't be read")
            return
        except OSError:
            return
        try:
            st = os.fstat(fd)
            if not stat.S_ISREG(st.st_mode):
                return
            if st.st_nlink != 1:
                seen.add(key)
                self.tamper(key, "has another hard link, so it isn't copied")
                return
            if s.rotating:
                ident = f"{st.st_dev}:{st.st_ino}"
                seen.add(ident)
                self.copy_rotating(s, ident, fd, st)
            else:
                seen.add(key)
                self.copy_growing(s, key, fd, st)
        finally:
            os.close(fd)

    def copy_growing(self, s, key, fd, st):
        e = self.state["files"].get(key)
        if e is None:
            e = {"store": s.name, "seg": 1, "off": 0}
            self.state["files"][key] = e
            self.dirty = True
        elif e.get("gone") or [e["dev"], e["ino"]] != [st.st_dev, st.st_ino]:
            self.restart(key, e, "reappeared" if e.get("gone") else "replaced by another file")
        elif st.st_size < e["off"]:
            self.restart(key, e, f"shrank from {e['off']} to {st.st_size} bytes")
        elif [st.st_size, st.st_ctime_ns] == [e["size"], e["ctime"]] and e["off"] >= st.st_size:
            return
        elif e["off"] and digest(os.pread(fd, e["tlen"], e["off"] - e["tlen"])) != e["tail"]:
            self.restart(key, e, f"rewritten before byte {e['off']}")
        e.update(dev=st.st_dev, ino=st.st_ino, size=st.st_size, ctime=st.st_ctime_ns)
        e.pop("gone", None)
        # A new copy's entry must be saved before the copy exists.
        if self.dirty:
            self.save()
        self.append(key, e, fd, st.st_size)

    def restart(self, key, e, why):
        e["seg"] += 1
        e["off"] = 0
        e.pop("gone", None)
        e.pop("gz", None)
        e.pop("gztail", None)
        self.warn(key, f"source {why}; copying it anew to {os.path.basename(mirror(self.dest, key, e))}")

    def append(self, key, e, fd, size):
        if e["off"] >= size:
            return
        if self.budget <= 0:
            self.full()
            return
        out = os.open(mirror(self.dest, key, e), os.O_RDWR | os.O_APPEND | os.O_CREAT | os.O_NOFOLLOW, 0o600)
        try:
            while e["off"] < size and self.budget > 0:
                data = os.pread(fd, min(CHUNK, size - e["off"], self.budget), e["off"])
                if not data:
                    break
                if e.get("gz"):
                    # Another gzip member; we keep the tail, which the
                    # compressed copy doesn't show us.
                    packed = gzip.compress(data)
                    os.write(out, packed)
                    self.budget -= len(packed)
                    tail = (base64.b64decode(e["gztail"]) + data)[-TAIL:]
                    e["gztail"] = base64.b64encode(tail).decode("ascii")
                else:
                    # A nearly full disk can take only part of it.
                    data = data[: os.write(out, data)]
                    self.budget -= len(data)
                e["off"] += len(data)
            msize = os.fstat(out).st_size
            if e.get("gz"):
                tail = base64.b64decode(e["gztail"])
            else:
                # The copy's last bytes are the source's just before e["off"].
                tail = os.pread(out, TAIL, max(0, msize - TAIL))
            set_tail(e, tail)
            # The next pass can't tell e["off"] from the size of a gzipped
            # copy, or one begun again after its older part aged out.
            if e.get("gz") or msize != e["off"]:
                self.dirty = True
        finally:
            os.close(out)

    def copy_rotating(self, s, ident, fd, st):
        """Append the file FD (IDENT, with stat ST) once, unless we have."""
        rot = self.state.setdefault("rot", {}).setdefault(s.name, {})
        sig = [st.st_mtime_ns, st.st_size]
        if rot.get(ident) == sig:
            return
        data = b""
        while len(data) < st.st_size:
            chunk = os.pread(fd, CHUNK, len(data))
            if not chunk:
                break
            data += chunk
        if len(data) > self.budget:
            self.full()
            return
        cur = self.state.setdefault("rotfile", {})
        path = os.path.join(self.dest, s.name, cur.get(s.name, ""))
        # Compressed (so gone) or never started: a new one.
        if not cur.get(s.name) or not os.path.exists(path):
            cur[s.name] = f"requests-{now_utc():%Y%m%dT%H%M%S%fZ}.jsonl"
            path = os.path.join(self.dest, s.name, cur[s.name])
        with open(path, "ab", opener=private) as f:
            f.write(data)
        self.budget -= len(data)
        rot[ident] = sig
        self.dirty = True

    def age_out(self):
        cutoff = time.time() - self.days * 86400
        rotating = {s.name for s in self.stores if s.rotating}
        # TRANSITION(2026-12-21): drop goose's older chained copies.
        if self.state.pop("chain", None) is not None:
            self.dirty = True
        for top, _dirs, files in os.walk(self.dest):
            old = os.path.relpath(top, self.dest) in rotating
            for f in files:
                if f.startswith(".") and top == self.dest:
                    continue
                p = os.path.join(top, f)
                if os.lstat(p).st_mtime < cutoff or (old and (f == ".prev" or OLD_CHAIN.fullmatch(f))):
                    os.unlink(p)
                    # Its size may have been our only record of its growth.
                    self.dirty = True
        files = self.state["files"]
        for key in [k for k, e in files.items() if e.get("gone") and not os.path.exists(mirror(self.dest, k, e))]:
            del files[key]
            self.dirty = True

    def compress_idle(self):
        """Compress copies that haven't grown in IDLE seconds (a rotating
        store's in ROT_IDLE), and past days' event logs, keeping each
        one's mtime, so it ages as before."""
        cutoff = time.time() - IDLE
        rot_cutoff = time.time() - ROT_IDLE
        current = {mirror(self.dest, k, e): e for k, e in self.state["files"].items() if not e.get("gz")}
        rotating = {s.name for s in self.stores if s.rotating}
        for top, _dirs, files in os.walk(self.dest):
            rot = os.path.relpath(top, self.dest) in rotating
            for f in files:
                p = os.path.join(top, f)
                if f.startswith(".") or f.endswith((".gz", ".zst")) or os.path.exists(p + ".gz"):
                    continue
                if top == self.dest:
                    m = EVENTS.fullmatch(f)
                    if not m or m.group(1) >= today():
                        continue
                elif os.lstat(p).st_mtime >= (rot_cutoff if rot else cutoff):
                    continue
                with open(p, "rb") as src:
                    data = src.read()
                if rot and zstd is not None:
                    ext, packed = ".zst", zstd.compress(data, options=ZSTD_LONG)
                else:
                    ext, packed = ".gz", gzip.compress(data)
                write_new(p + ext + ".new", packed, replace=True)
                st = os.lstat(p)
                os.utime(p + ext + ".new", ns=(st.st_atime_ns, st.st_mtime_ns))
                os.replace(p + ext + ".new", p + ext)
                e = current.get(p)
                if e is not None:
                    e["gz"] = True
                    e["gztail"] = base64.b64encode(data[-TAIL:]).decode("ascii")
                    self.dirty = True
                os.unlink(p)


def private(path, flags):
    return os.open(path, flags | os.O_NOFOLLOW, 0o600)


def write_new(path, data, replace=False):
    """Write DATA to a new file PATH (or, with REPLACE, whatever's there)."""
    flags = os.O_WRONLY | os.O_CREAT | os.O_NOFOLLOW | (os.O_TRUNC if replace else os.O_EXCL)
    fd = os.open(path, flags, 0o600)
    try:
        view = memoryview(data)
        while view:
            view = view[os.write(fd, view) :]
    finally:
        os.close(fd)


def open_dir(name, dfd):
    try:
        return os.open(name, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW, dir_fd=dfd)
    except OSError:
        return None


def flat(path):
    """A file name for a source's PATH (bytes) under its store."""
    name = quote(path, safe="")
    if len(name) > NAME_MAX:
        name = hashlib.sha256(path).hexdigest() + "-" + name[-(NAME_MAX - 70) :]
    return name


def mirror(dest, key, e):
    return os.path.join(dest, key) + ("" if e["seg"] == 1 else f".{e['seg']}") + (".gz" if e.get("gz") else "")


def digest(data):
    return base64.b64encode(hashlib.sha256(data).digest()).decode("ascii") + f":{len(data)}"


def set_tail(e, tail):
    """Record TAIL, the last bytes we copied, in entry E."""
    e["tlen"] = len(tail)
    e["tail"] = digest(tail)


def tree_size(top):
    return sum(os.lstat(os.path.join(d, f)).st_size for d, _s, fs in os.walk(top) for f in fs)


def cap():
    return int(os.environ.get("COMPART_TRANSCRIPTS_MAX_BYTES", 1 << 30))


class Lock:
    # A file object, not a bare descriptor, so Python closes it (which
    # drops the lock) once the Lock goes away. Each pass makes a new
    # Lock, and follow mode passes every INTERVAL seconds, so a leaked
    # descriptor per pass once stopped its copying after ~34 minutes.
    def __init__(self, path, mode):
        self.f = os.fdopen(os.open(path, os.O_RDONLY | os.O_CREAT | os.O_NOFOLLOW, 0o600), "rb")
        self.mode = mode

    def take(self, block=True):
        try:
            fcntl.flock(self.f, self.mode | (0 if block else fcntl.LOCK_NB))
            return True
        except BlockingIOError:
            return False

    def release(self):
        self.f.close()


class Alerts:
    """Tell you of alarms while the session runs: on stdout (compart makes
    that the session's stderr), and as a desktop notification if we can,
    since a harness's full screen can hide the first. An agent can cause
    alarms, so we tell you at most every ALERT_INTERVAL seconds, of all
    since the last time. The text is ours, or percent-encoded names, so
    an agent can't put escape sequences in it."""

    def __init__(self, dest):
        self.dest = dest
        self.waiting = []
        self.last = None

    def send(self):
        now = time.monotonic()
        if not self.waiting or (self.last is not None and now - self.last < ALERT_INTERVAL):
            return
        lines = self.waiting[:ALERT_LINES]
        if len(self.waiting) > ALERT_LINES:
            lines.append(f"and {len(self.waiting) - ALERT_LINES} more")
        self.waiting = []
        self.last = now
        text = "\n".join([*lines, f"See {self.dest}/events-*.log."])
        # In threads, so a stuck terminal or desktop can't stop the copying.
        for tell in (tell_session, tell_desktop):
            threading.Thread(target=tell, args=(text,), daemon=True).start()


ALERT_TITLE = "compart: WARNING: an agent may be hiding what it does"


def tell_session(text):
    message = f"{ALERT_TITLE}:\n{text}\n"
    if os.isatty(1):
        # Ring the bell; and a full-screen program's terminal needs the \r.
        message = "\a\r\n" + message.replace("\n", "\r\n")
    try:
        os.write(1, message.encode())
    except OSError:
        pass  # The terminal's gone.


def tell_desktop(text):
    # Critical, so it stays until you dismiss it. Its body is markup.
    command = ["notify-send", "--app-name=compart", "--urgency=critical", "--", ALERT_TITLE, html.escape(text, quote=False)]
    try:
        subprocess.run(command, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30)
    except (OSError, subprocess.TimeoutExpired):
        pass  # There's no notify-send, or no desktop.


def one_pass(dest, days, stores, report=False, alerts=None):
    """Make one pass; with REPORT, warn on stderr of what's new to warn
    of; with ALERTS, add it there. Return whether there's room for more
    copies."""
    p = None
    lock = Lock(os.path.join(dest, ".lock"), fcntl.LOCK_EX)
    try:
        lock.take()
        p = Pass(dest, days, stores, cap())
        p.run(report)
    finally:
        lock.release()
        if p and alerts:
            alerts.waiting += p.alarms
    if p.reported:
        print("compart: WARNING: this workspace's transcripts were changed as no harness does, which may hide what an agent did:", file=sys.stderr)
        for line in p.reported:
            print(f"  {line}", file=sys.stderr)
        print(f"compart: see {dest}/events-*.log, and compare each copy with the one before it.", file=sys.stderr)
    return not p.state["full"]


def parse_stores(args):
    stores = []
    for i in range(0, len(args), 5):
        name, copy, rel, pattern, options = args[i : i + 5]
        opts = set() if options == "-" else set(options.split(","))
        if opts - {"flat", "rotating"}:
            raise ValueError(f"unknown store options: {options}")
        stores.append(Store(name, copy, rel, pattern, "flat" in opts, "rotating" in opts))
    return stores


def main(argv):
    mode = argv[1] if len(argv) > 1 else ""
    if len(argv) < 4 or not (mode == "copy" or mode.startswith("follow=")) or (len(argv) - 4) % 5:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    dest, days = argv[2], int(argv[3])
    if days < 1:
        print("transcript-copy.py: DAYS must be at least 1", file=sys.stderr)
        return 2
    stores = parse_stores(argv[4:])
    os.makedirs(dest, mode=0o700, exist_ok=True)
    if mode != "copy":
        # Readable once that process exits; so waiting on it is our sleep.
        pidfd = os.pidfd_open(int(mode[len("follow=") :]))

        def alive(timeout):
            return not select.select([pidfd], [], [], timeout)[0]

        lock = Lock(os.path.join(dest, ".follow.lock"), fcntl.LOCK_EX)
        while not lock.take(block=False):
            if not alive(INTERVAL):
                return 0
        alerts = Alerts(dest)
        while alive(0):
            # Keep going after an error (e.g., a full disk), which may pass.
            try:
                one_pass(dest, days, stores, alerts=alerts)
            except OSError as err:
                print(f"{now_utc():%Y-%m-%dT%H:%M:%SZ} {err}", file=sys.stderr, flush=True)
            alerts.send()
            alive(INTERVAL)
    if not one_pass(dest, days, stores, report=mode == "copy"):
        print(f"compart: WARNING: this workspace's transcripts reached {cap()} bytes, so I've stopped copying them; see {dest}.", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
