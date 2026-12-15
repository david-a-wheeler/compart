#!/usr/bin/python3 -I
"""display-watch-test.py: check that compart-display-watch's owner_set
matches the events python-xlib really makes for a clipboard change, and
only those. It needs no X server: a stand-in display gets python-xlib's
own xfixes registration, and we parse events in X's wire format with
the classes it registered. ci.sh runs it; it exits 0 if all is well,
saying SKIPPED if there's no python3-xlib."""

import importlib.machinery
import importlib.util
import os
import struct
import sys

try:
    from Xlib import display
    from Xlib.ext import xfixes
except ImportError:
    print("SKIPPED: compart-display-watch's test (no python3-xlib).")
    sys.exit(0)

here = os.path.dirname(os.path.abspath(__file__))
path = os.path.join(here, "..", "bin", "compart-display-watch")
loader = importlib.machinery.SourceFileLoader("compart_display_watch", path)
spec = importlib.util.spec_from_loader(loader.name, loader)
watch = importlib.util.module_from_spec(spec)
loader.exec_module(watch)


class Names:
    pass


class LowLevel:
    """What python-xlib's registration calls on the protocol display."""

    def __init__(self):
        self.classes = {}

    def add_extension_event(self, code, evt, subcode=None):
        self.classes[(code, subcode)] = evt

    def get_resource_class(self, name, default=None):
        return lambda display, rid: rid


class StandIn:
    """Just enough of an Xlib.display.Display for xfixes.init."""

    def __init__(self):
        self.display = LowLevel()
        self.extension_event = Names()

    def extension_add_method(self, *args):
        pass

    def extension_add_event(self, *args):
        display.Display.extension_add_event(self, *args)

    def extension_add_subevent(self, *args):
        display.Display.extension_add_subevent(self, *args)


class Info:
    first_event = 87


d = StandIn()
xfixes.init(d, Info())
want = d.extension_event.SetSelectionOwnerNotify
failures = 0


def check(what, code, subcode, expect):
    global failures
    cls = d.display.classes[(Info.first_event, subcode)]
    data = struct.pack("=BBHIIIII8x", code, subcode, 1, 2, 3, 4, 5, 6)
    if watch.owner_set(cls(binarydata=data, display=d.display), want) != expect:
        print(f"FAILED: compart-display-watch: {what}")
        failures += 1


check("a clipboard change", Info.first_event, xfixes.XFixesSetSelectionOwnerNotify, True)
check("a clipboard change by SendEvent", Info.first_event | 0x80,
      xfixes.XFixesSetSelectionOwnerNotify, True)
check("an owner's window closing", Info.first_event,
      xfixes.XFixesSelectionWindowDestroyNotify, False)
check("an owner's connection closing", Info.first_event,
      xfixes.XFixesSelectionClientCloseNotify, False)
sys.exit(1 if failures else 0)
