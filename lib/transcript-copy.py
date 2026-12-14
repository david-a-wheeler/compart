#!/usr/bin/env python3
"""Copy a compartment's harness transcripts into its dossier, where no agent
can change or remove them.

Usage: transcript-copy.py copy|follow[=PID] DEST DAYS [NAME COPY REL]...

compart-transcripts runs this outside every sandbox; see compartments.md,
"Transcripts". DEST is the dossier's logs/transcripts. Each NAME COPY REL
is a store (see lib/transcript-stores): COPY is the compartment's own
copy of a private directory (in the dossier's state/), and REL is the
store's path inside it ("" for COPY itself). The agent controls
everything under COPY, so we open every path through directory file
descriptors with O_NOFOLLOW, and copy only regular *.jsonl files with
one link (a hard link could be one of your files).

"copy" makes one pass; "follow=PID" makes one every few seconds until
process PID (the compart that started it) exits, then a last one. Only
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
- notes what no harness does, and which may hide what an agent did:
  each of these, and a path in a store that's a symlink, unreadable, a
  regular file with another hard link, or a *.jsonl that isn't a
  regular file (later entries there aren't copied). It records each in
  DEST/events-DATE.log (once, while it lasts), as well as a deleted
  source (harnesses delete sessions), and "copy" warns you on stderr of
  those not warned of yet.
- deletes copies and event logs that gained nothing in DAYS days. With
  DAYS 0, it copies nothing, and so deletes them all.
- stops copying once DEST holds COMPART_TRANSCRIPTS_MAX_BYTES (default
  1 GB), saying so on stderr and in the event log, so an agent that
  shrinks a file over and over can't fill your disk. It resumes, where
  each file left off, once aging frees space.

We keep each source's progress in DEST/.state.json.
"""

import base64
import datetime
import fcntl
import hashlib
import json
import os
import select
import stat
import sys
import time
from urllib.parse import quote

CHUNK = 1 << 20
TAIL = 4096
MAX_DEPTH = 12
MAX_FILES = 20000
INTERVAL = 2
NAME_MAX = 200


def now_utc():
    return datetime.datetime.now(datetime.timezone.utc)


class Pass:
    """One pass over every store."""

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
        self.dirty = False
        self.tampered_now = set()
        self.reported = []

    def event(self, message):
        t = now_utc()
        line = f"{t.strftime('%Y-%m-%dT%H:%M:%SZ')} {message}\n"
        path = os.path.join(self.dest, f"events-{t.strftime('%Y-%m-%d')}.log")
        with open(path, "a", encoding="ascii", opener=private) as f:
            f.write(line)

    def warn(self, key, why):
        """Record WHY about KEY, and say it at the next "copy"."""
        self.event(f"{key}: {why}")
        self.state.setdefault("unreported", []).append(f"{key}: {why}")
        self.dirty = True

    def tamper(self, key, why):
        """KEY is as no harness leaves it (WHY), which hides what follows."""
        self.tampered_now.add(key)
        tampered = self.state.setdefault("tampered", {})
        if tampered.get(key) != why:
            tampered[key] = why
            self.warn(key, why)

    def run(self, report):
        if self.days > 0:
            used = tree_size(self.dest)
            self.budget -= used
            if self.budget > 0 and self.state["full"]:
                self.state["full"] = False
                self.dirty = True
            for name, copy, rel in self.stores:
                self.copy_store(name, copy, rel)
        self.age_out()
        if report and self.state.get("unreported"):
            self.reported = self.state["unreported"]
            self.state["unreported"] = []
            self.dirty = True
        if self.dirty:
            tmp = self.state_path + ".new"
            with open(tmp, "w", encoding="ascii", opener=private) as f:
                json.dump(self.state, f)
            os.replace(tmp, self.state_path)

    def copy_store(self, name, copy, rel):
        os.makedirs(os.path.join(self.dest, name), mode=0o700, exist_ok=True)
        seen = set()
        complete = True
        fd = open_dir(copy, None)
        for part in rel.split("/") if rel else []:
            if fd is None:
                break
            sub = None
            try:
                st = os.stat(part, dir_fd=fd, follow_symlinks=False)
                if stat.S_ISLNK(st.st_mode):
                    self.tamper(name, f"its store, {rel}, is a symlink")
                elif (sub := open_dir(part, fd)) is None:
                    self.tamper(name, f"its store, {rel}, can't be read")
            except FileNotFoundError:
                pass
            except PermissionError:
                self.tamper(name, f"its store, {rel}, can't be read")
            os.close(fd)
            fd = sub
        if name in self.tampered_now:
            complete = False
        elif fd is not None:
            complete = self.walk(name, fd, b"", 0, seen)
        # Said once, not at every pass, while it lasts.
        partial = self.state.setdefault("partial", [])
        if not complete:
            if name not in partial:
                partial.append(name)
                self.dirty = True
                self.event(f"{name}: unreadable, over {MAX_FILES} files, or nested over {MAX_DEPTH} deep; copying what I can")
            return
        if name in partial:
            partial.remove(name)
            self.dirty = True
        tampered = self.state.setdefault("tampered", {})
        for key in [k for k in tampered if (k == name or k.startswith(name + "/")) and k not in self.tampered_now]:
            del tampered[key]
            self.dirty = True
            self.event(f"{key}: looks as a harness leaves it again")
        for key, e in self.state["files"].items():
            if e["store"] == name and key not in seen and not e.get("gone"):
                self.event(f"{key}: source deleted")
                e["gone"] = True
                self.dirty = True

    def walk(self, name, dfd, prefix, depth, seen):
        """Copy each *.jsonl under directory DFD (which we close); return
        False if we stopped at a limit."""
        complete = True
        try:
            try:
                entries = sorted(os.fsencode(e.name) for e in os.scandir(dfd))
            except OSError:
                return False
            for n in entries:
                key = f"{name}/{flat(prefix + n)}"
                try:
                    st = os.stat(n, dir_fd=dfd, follow_symlinks=False)
                except PermissionError:
                    self.tamper(key, "can't be examined")
                    complete = False
                    continue
                except OSError:
                    continue
                if stat.S_ISLNK(st.st_mode):
                    # Not "deleted": what's written through it is hidden.
                    seen.add(key)
                    self.tamper(key, "is a symlink, so what's written through it isn't copied")
                elif stat.S_ISDIR(st.st_mode):
                    if depth >= MAX_DEPTH:
                        complete = False
                        continue
                    sub = open_dir(n, dfd)
                    if sub is None:
                        self.tamper(key, "is a directory that can't be read")
                        complete = False
                    else:
                        complete &= self.walk(name, sub, prefix + n + b"/", depth + 1, seen)
                elif n.endswith(b".jsonl"):
                    if len(seen) >= MAX_FILES:
                        return False
                    seen.add(key)
                    if stat.S_ISREG(st.st_mode):
                        self.copy_file(name, key, n, dfd)
                    else:
                        self.tamper(key, "isn't a regular file")
        finally:
            os.close(dfd)
        return complete

    def copy_file(self, name, key, n, dfd):
        try:
            fd = os.open(n, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=dfd)
        except PermissionError:
            self.tamper(key, "can't be read")
            return
        except OSError:
            return
        try:
            st = os.fstat(fd)
            if not stat.S_ISREG(st.st_mode):
                return
            if st.st_nlink != 1:
                self.tamper(key, "has another hard link, so it isn't copied")
                return
            e = self.state["files"].get(key)
            if e is None:
                e = {"store": name, "seg": 1, "off": 0}
                self.state["files"][key] = e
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
            self.dirty = True
            self.append(key, e, fd, st.st_size)
        finally:
            os.close(fd)

    def restart(self, key, e, why):
        e["seg"] += 1
        e["off"] = 0
        e.pop("gone", None)
        self.warn(key, f"source {why}; copying it anew to {os.path.basename(mirror(self.dest, key, e))}")

    def append(self, key, e, fd, size):
        if e["off"] >= size:
            return
        if self.budget <= 0:
            if not self.state["full"]:
                self.state["full"] = True
                self.event(f"transcripts are full ({cap()} bytes); copying nothing more until older ones age out")
            return
        out = os.open(mirror(self.dest, key, e), os.O_RDWR | os.O_APPEND | os.O_CREAT | os.O_NOFOLLOW, 0o600)
        try:
            while e["off"] < size and self.budget > 0:
                data = os.pread(fd, min(CHUNK, size - e["off"], self.budget), e["off"])
                if not data:
                    break
                os.write(out, data)
                e["off"] += len(data)
                self.budget -= len(data)
            # The copy's last bytes are the source's just before e["off"].
            msize = os.fstat(out).st_size
            e["tlen"] = min(TAIL, msize)
            e["tail"] = digest(os.pread(out, e["tlen"], msize - e["tlen"]))
        finally:
            os.close(out)

    def age_out(self):
        cutoff = time.time() - self.days * 86400
        for top, _dirs, files in os.walk(self.dest):
            for f in files:
                p = os.path.join(top, f)
                if f.startswith(".") and top == self.dest:
                    continue
                if os.lstat(p).st_mtime < cutoff or self.days == 0:
                    os.unlink(p)
        files = self.state["files"]
        for key in [k for k, e in files.items() if e.get("gone") and not os.path.exists(mirror(self.dest, k, e))]:
            del files[key]
            self.dirty = True
        if self.days == 0 and files:
            files.clear()
            self.dirty = True


def private(path, flags):
    return os.open(path, flags | os.O_NOFOLLOW, 0o600)


def open_dir(name, dfd):
    try:
        return os.open(name, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW, dir_fd=dfd)
    except OSError:
        return None


def flat(path):
    """A file name for a source's PATH (bytes) under its store."""
    name = quote(path, safe="")
    if len(name) > NAME_MAX:
        name = hashlib.sha256(path).hexdigest() + "-" + name[-(NAME_MAX - 70):]
    return name


def mirror(dest, key, e):
    return os.path.join(dest, key) + ("" if e["seg"] == 1 else f".{e['seg']}")


def digest(data):
    return base64.b64encode(hashlib.sha256(data).digest()).decode("ascii") + f":{len(data)}"


def tree_size(top):
    return sum(os.lstat(os.path.join(d, f)).st_size for d, _s, fs in os.walk(top) for f in fs)


def cap():
    return int(os.environ.get("COMPART_TRANSCRIPTS_MAX_BYTES", 1 << 30))


class Lock:
    def __init__(self, path, mode):
        self.fd = os.open(path, os.O_RDONLY | os.O_CREAT | os.O_NOFOLLOW, 0o600)
        self.mode = mode

    def take(self, block=True):
        try:
            fcntl.flock(self.fd, self.mode | (0 if block else fcntl.LOCK_NB))
            return True
        except BlockingIOError:
            return False

    def release(self):
        fcntl.flock(self.fd, fcntl.LOCK_UN)


def one_pass(dest, days, stores, report=False):
    """Make one pass; with REPORT, warn on stderr of what's new to warn
    of. Return whether there's room for more copies."""
    lock = Lock(os.path.join(dest, ".lock"), fcntl.LOCK_EX)
    lock.take()
    try:
        p = Pass(dest, days, stores, cap())
        p.run(report)
    finally:
        lock.release()
    if p.reported:
        print("compart: WARNING: this workspace's transcripts were changed as no harness does, which may hide what an agent did:", file=sys.stderr)
        for line in p.reported:
            print(f"  {line}", file=sys.stderr)
        print(f"compart: see {dest}/events-*.log, and compare each copy with the one before it.", file=sys.stderr)
    return not p.state["full"]


def main(argv):
    mode = argv[1] if len(argv) > 1 else ""
    if len(argv) < 4 or not (mode == "copy" or mode.startswith("follow=")) or (len(argv) - 4) % 3:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    dest, days = argv[2], int(argv[3])
    stores = [tuple(argv[i : i + 3]) for i in range(4, len(argv), 3)]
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
        while alive(0):
            # Keep going after an error (e.g., a full disk), which may pass.
            try:
                one_pass(dest, days, stores)
            except OSError as err:
                print(f"{now_utc():%Y-%m-%dT%H:%M:%SZ} {err}", file=sys.stderr, flush=True)
            alive(INTERVAL)
    if not one_pass(dest, days, stores, report=mode == "copy"):
        print(f"compart: WARNING: this workspace's transcripts reached {cap()} bytes, so I've stopped copying them; see {dest}.", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
