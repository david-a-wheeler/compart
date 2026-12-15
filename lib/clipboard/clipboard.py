"""wl-copy and wl-paste for a compartment: they ask compart, through the
sockets in COMPART_DISPLAY_DIR, rather than connecting to the
compartment's weston, which would open its window. Text only, and no
primary selection. See compartments.md, "The clipboard".

Usage: python3 -I clipboard.py copy|paste [wl-copy's or wl-paste's ARGUMENTS...]
"""

import argparse
import os
import socket
import sys

TEXT_TYPES = ("TEXT", "STRING", "UTF8_STRING")
# What wl-paste --list-types shows for text.
LIST_TYPES = "text/plain;charset=utf-8\ntext/plain\nUTF8_STRING\nSTRING\nTEXT\n"


def is_text(mime):
    return mime is None or mime.startswith("text/") or mime in TEXT_TYPES


def fail(name, message):
    print(f"{name} (compart): {message}", file=sys.stderr)
    sys.exit(1)


def connect(name, which):
    """A connection to compart's clipboard socket WHICH ("out" or "in")."""
    d = os.environ.get("COMPART_DISPLAY_DIR", "")
    if not d:
        fail(name, "no clipboard here (no COMPART_DISPLAY_DIR).")
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.settimeout(10)
    try:
        s.connect(os.path.join(d, f"clipboard-{which}"))
    except OSError as e:
        fail(name, f"no clipboard here ({e.strerror}).")
    return s


def receive(s):
    chunks = []
    try:
        while True:
            b = s.recv(65536)
            if not b:
                break
            chunks.append(b)
    except OSError:
        pass
    return b"".join(chunks)


def copy(args):
    p = argparse.ArgumentParser(prog="wl-copy", description="Copy text to your desktop's clipboard, if this workspace's policy (clipboard-out) allows.")
    p.add_argument("-o", "--paste-once", action="store_true")
    p.add_argument("-f", "--foreground", action="store_true")
    p.add_argument("-c", "--clear", action="store_true")
    p.add_argument("-p", "--primary", action="store_true")
    p.add_argument("-n", "--trim-newline", action="store_true")
    p.add_argument("-t", "--type")
    p.add_argument("-s", "--seat")
    p.add_argument("-r", "--regular", action="store_true")
    p.add_argument("-v", "--version", action="store_true")
    p.add_argument("text", nargs="*")
    a = p.parse_args(args)
    if a.version:
        print("wl-copy (compart's stand-in)")
        return
    if not is_text(a.type):
        fail("wl-copy", f"only text can be copied here, not {a.type}.")
    if a.primary or a.clear:
        # No primary selection here, and nothing of ours to clear.
        return
    if a.text:
        data = " ".join(a.text).encode()
    else:
        data = sys.stdin.buffer.read()
    if a.trim_newline and data.endswith(b"\n"):
        data = data[:-1]
    s = connect("wl-copy", "out")
    try:
        s.sendall(data)
        s.shutdown(socket.SHUT_WR)
    except OSError:
        pass  # compart may have refused before reading it all.
    reply = receive(s).decode(errors="replace").strip()
    if reply != "ok":
        fail("wl-copy", reply or "compart didn't copy it (no reply).")


def paste(args):
    p = argparse.ArgumentParser(prog="wl-paste", description="Print your desktop clipboard's text, if this workspace's policy (clipboard-in) allows.")
    p.add_argument("-l", "--list-types", action="store_true")
    p.add_argument("-p", "--primary", action="store_true")
    p.add_argument("-n", "--no-newline", action="store_true")
    p.add_argument("-t", "--type")
    p.add_argument("-s", "--seat")
    p.add_argument("-w", "--watch", nargs=argparse.REMAINDER)
    p.add_argument("-v", "--version", action="store_true")
    a = p.parse_args(args)
    if a.version:
        print("wl-paste (compart's stand-in)")
        return
    if a.watch is not None:
        fail("wl-paste", "--watch isn't available here.")
    if a.primary:
        return
    if not a.list_types and not is_text(a.type):
        fail("wl-paste", f"only text can be pasted here, not {a.type}.")
    s = connect("wl-paste", "in")
    try:
        s.shutdown(socket.SHUT_WR)
    except OSError:
        pass
    reply = receive(s)
    if reply[:1] != b"y":
        # Refused: say so, but succeed with nothing, so the program
        # doesn't try another way (e.g., through weston).
        print("wl-paste (compart): this workspace's policy (clipboard-in) doesn't let programs in this compartment read your clipboard.", file=sys.stderr)
        return
    data = reply[1:]
    if a.list_types:
        if data:
            sys.stdout.write(LIST_TYPES)
        return
    if data and not a.no_newline and not data.endswith(b"\n"):
        data += b"\n"
    sys.stdout.buffer.write(data)


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in ("copy", "paste"):
        print(__doc__.strip().splitlines()[-1], file=sys.stderr)
        sys.exit(2)
    (copy if sys.argv[1] == "copy" else paste)(sys.argv[2:])


if __name__ == "__main__":
    main()
