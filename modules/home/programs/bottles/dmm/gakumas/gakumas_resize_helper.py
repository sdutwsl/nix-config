#!/usr/bin/env python3
"""Keep the Gakuen Idolmaster (gakumas) X11 window freely resizable without overriding its size."""

import ctypes
import fcntl
import sys
import time

LOCK_PATH = "/tmp/gakumas-resize-helper.lock"

PMinSize = 1 << 4
PMaxSize = 1 << 5
PAspect = 1 << 7

PropertyChangeMask = 1 << 22
StructureNotifyMask = 1 << 17

DestroyNotify = 17
ConfigureNotify = 22
PropertyNotify = 28

PropModeReplace = 0

MWM_HINTS_FUNCTIONS = 1 << 0
MWM_HINTS_DECORATIONS = 1 << 1
MWM_FUNC_RESIZE = 1 << 1
MWM_DECOR_RESIZEH = 1 << 2


class Aspect(ctypes.Structure):
    _fields_ = [("x", ctypes.c_int), ("y", ctypes.c_int)]


class XSizeHints(ctypes.Structure):
    _fields_ = [
        ("flags", ctypes.c_long),
        ("x", ctypes.c_int), ("y", ctypes.c_int),
        ("width", ctypes.c_int), ("height", ctypes.c_int),
        ("min_width", ctypes.c_int), ("min_height", ctypes.c_int),
        ("max_width", ctypes.c_int), ("max_height", ctypes.c_int),
        ("width_inc", ctypes.c_int), ("height_inc", ctypes.c_int),
        ("min_aspect", Aspect), ("max_aspect", Aspect),
        ("base_width", ctypes.c_int), ("base_height", ctypes.c_int),
        ("win_gravity", ctypes.c_int),
    ]


class XWindowAttributes(ctypes.Structure):
    _fields_ = [
        ("x", ctypes.c_int), ("y", ctypes.c_int),
        ("width", ctypes.c_int), ("height", ctypes.c_int),
        ("border_width", ctypes.c_int), ("depth", ctypes.c_int),
        ("visual", ctypes.c_void_p), ("root", ctypes.c_ulong),
        ("c_class", ctypes.c_int), ("bit_gravity", ctypes.c_int),
        ("win_gravity", ctypes.c_int), ("backing_store", ctypes.c_int),
        ("backing_planes", ctypes.c_ulong), ("backing_pixel", ctypes.c_ulong),
        ("save_under", ctypes.c_int), ("colormap", ctypes.c_ulong),
        ("map_installed", ctypes.c_int), ("map_state", ctypes.c_int),
        ("all_event_masks", ctypes.c_long), ("your_event_mask", ctypes.c_long),
        ("do_not_propagate_mask", ctypes.c_long), ("override_redirect", ctypes.c_int),
        ("screen", ctypes.c_void_p),
    ]


class XAnyEvent(ctypes.Structure):
    _fields_ = [
        ("type", ctypes.c_int),
        ("serial", ctypes.c_ulong),
        ("send_event", ctypes.c_int),
        ("display", ctypes.c_void_p),
        ("window", ctypes.c_ulong),
    ]


class XPropertyEvent(ctypes.Structure):
    _fields_ = [
        ("type", ctypes.c_int),
        ("serial", ctypes.c_ulong),
        ("send_event", ctypes.c_int),
        ("display", ctypes.c_void_p),
        ("window", ctypes.c_ulong),
        ("atom", ctypes.c_ulong),
        ("time", ctypes.c_ulong),
        ("state", ctypes.c_int),
    ]


class XEvent(ctypes.Union):
    _fields_ = [
        ("type", ctypes.c_int),
        ("xany", XAnyEvent),
        ("xproperty", XPropertyEvent),
        ("pad", ctypes.c_long * 24),
    ]


ERROR_HANDLER_TYPE = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p)


def setup_x11():
    x11 = ctypes.CDLL("libX11.so.6")
    x11.XOpenDisplay.restype = ctypes.c_void_p
    x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
    x11.XCloseDisplay.argtypes = [ctypes.c_void_p]
    x11.XDefaultRootWindow.restype = ctypes.c_ulong
    x11.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
    x11.XInternAtom.restype = ctypes.c_ulong
    x11.XInternAtom.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int]
    x11.XQueryTree.argtypes = [
        ctypes.c_void_p,
        ctypes.c_ulong,
        ctypes.POINTER(ctypes.c_ulong),
        ctypes.POINTER(ctypes.c_ulong),
        ctypes.POINTER(ctypes.POINTER(ctypes.c_ulong)),
        ctypes.POINTER(ctypes.c_uint),
    ]
    x11.XFetchName.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.POINTER(ctypes.c_char_p)]
    x11.XFree.argtypes = [ctypes.c_void_p]
    x11.XGetWindowAttributes.argtypes = [
        ctypes.c_void_p,
        ctypes.c_ulong,
        ctypes.POINTER(XWindowAttributes),
    ]
    x11.XGetWindowProperty.argtypes = [
        ctypes.c_void_p,
        ctypes.c_ulong,
        ctypes.c_ulong,
        ctypes.c_long,
        ctypes.c_long,
        ctypes.c_int,
        ctypes.c_ulong,
        ctypes.POINTER(ctypes.c_ulong),
        ctypes.POINTER(ctypes.c_int),
        ctypes.POINTER(ctypes.c_ulong),
        ctypes.POINTER(ctypes.c_ulong),
        ctypes.POINTER(ctypes.c_void_p),
    ]
    x11.XChangeProperty.argtypes = [
        ctypes.c_void_p,
        ctypes.c_ulong,
        ctypes.c_ulong,
        ctypes.c_ulong,
        ctypes.c_int,
        ctypes.c_int,
        ctypes.c_void_p,
        ctypes.c_int,
    ]
    x11.XGetWMNormalHints.argtypes = [
        ctypes.c_void_p,
        ctypes.c_ulong,
        ctypes.POINTER(XSizeHints),
        ctypes.POINTER(ctypes.c_long),
    ]
    x11.XSetWMNormalHints.argtypes = [
        ctypes.c_void_p,
        ctypes.c_ulong,
        ctypes.POINTER(XSizeHints),
    ]
    x11.XSelectInput.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_long]
    x11.XNextEvent.argtypes = [ctypes.c_void_p, ctypes.POINTER(XEvent)]
    x11.XFlush.argtypes = [ctypes.c_void_p]
    x11.XSetErrorHandler.argtypes = [ERROR_HANDLER_TYPE]
    x11.XSetErrorHandler.restype = ctypes.c_void_p
    return x11


def find_gakumas_window(x11, dpy, win):
    name = ctypes.c_char_p()
    if x11.XFetchName(dpy, win, ctypes.byref(name)) and name.value:
        try:
            if name.value.decode(errors="replace").strip().lower() == "gakumas":
                attrs = XWindowAttributes()
                if x11.XGetWindowAttributes(dpy, win, ctypes.byref(attrs)) and attrs.width > 100 and attrs.height > 100:
                    return win
        finally:
            x11.XFree(name)

    r = ctypes.c_ulong()
    p = ctypes.c_ulong()
    children = ctypes.POINTER(ctypes.c_ulong)()
    n = ctypes.c_uint()
    if x11.XQueryTree(dpy, win, ctypes.byref(r), ctypes.byref(p), ctypes.byref(children), ctypes.byref(n)):
        found = None
        for i in range(n.value):
            found = find_gakumas_window(x11, dpy, children[i])
            if found:
                break
        if children:
            x11.XFree(children)
        return found
    return None


def unlock_resize(x11, dpy, wid, motif_atom):
    attrs = XWindowAttributes()
    if not x11.XGetWindowAttributes(dpy, wid, ctypes.byref(attrs)):
        return False

    min_w, min_h = 200, 200
    changed = False

    actual_type, actual_fmt = ctypes.c_ulong(), ctypes.c_int()
    nitems, bytes_after = ctypes.c_ulong(), ctypes.c_ulong()
    prop = ctypes.c_void_p()
    x11.XGetWindowProperty(
        dpy, wid, motif_atom, 0, 5, 0, 0,
        ctypes.byref(actual_type), ctypes.byref(actual_fmt),
        ctypes.byref(nitems), ctypes.byref(bytes_after), ctypes.byref(prop),
    )
    if prop.value:
        if nitems.value >= 5:
            vals = (ctypes.c_long * 5).from_address(prop.value)
            new_vals = (ctypes.c_long * 5)(*vals)
            need_motif = False
            if (new_vals[0] & MWM_HINTS_FUNCTIONS) and not (new_vals[1] & MWM_FUNC_RESIZE):
                new_vals[1] |= MWM_FUNC_RESIZE
                need_motif = True
            if (new_vals[0] & MWM_HINTS_DECORATIONS) and not (new_vals[2] & MWM_DECOR_RESIZEH):
                new_vals[2] |= MWM_DECOR_RESIZEH
                need_motif = True
            if need_motif:
                x11.XChangeProperty(dpy, wid, motif_atom, motif_atom, 32, PropModeReplace, new_vals, 5)
                changed = True
        x11.XFree(prop)

    hints = XSizeHints()
    supplied = ctypes.c_long()
    x11.XGetWMNormalHints(dpy, wid, ctypes.byref(hints), ctypes.byref(supplied))
    want_flags = (hints.flags & ~(PMaxSize | PAspect)) | PMinSize
    if (
        hints.flags != want_flags
        or hints.min_width != min_w
        or hints.min_height != min_h
        or hints.max_width != 0
        or hints.max_height != 0
    ):
        hints.flags = want_flags
        hints.min_width = min_w
        hints.min_height = min_h
        hints.max_width = 0
        hints.max_height = 0
        hints.min_aspect.x = hints.min_aspect.y = 0
        hints.max_aspect.x = hints.max_aspect.y = 0
        x11.XSetWMNormalHints(dpy, wid, ctypes.byref(hints))
        changed = True

    if changed:
        x11.XFlush(dpy)
    return True


def main():
    lock_fd = open(LOCK_PATH, "w")
    try:
        fcntl.flock(lock_fd.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return 0

    x11 = setup_x11()

    @ERROR_HANDLER_TYPE
    def _on_x_error(_dpy, _err):
        return 0

    x11.XSetErrorHandler(_on_x_error)

    dpy = x11.XOpenDisplay(None)
    if not dpy:
        return 1

    try:
        root = x11.XDefaultRootWindow(dpy)
        motif_atom = x11.XInternAtom(dpy, b"_MOTIF_WM_HINTS", 0)
        normal_hints_atom = x11.XInternAtom(dpy, b"WM_NORMAL_HINTS", 0)

        wid = None
        deadline = time.monotonic() + 120.0
        while time.monotonic() < deadline:
            wid = find_gakumas_window(x11, dpy, root)
            if wid:
                break
            time.sleep(0.5)

        if not wid:
            return 0

        x11.XSelectInput(dpy, wid, PropertyChangeMask | StructureNotifyMask)
        unlock_resize(x11, dpy, wid, motif_atom)

        ev = XEvent()
        while True:
            x11.XNextEvent(dpy, ctypes.byref(ev))
            if ev.type == DestroyNotify and ev.xany.window == wid:
                break
            if ev.type == PropertyNotify and ev.xproperty.window == wid:
                if ev.xproperty.atom in (motif_atom, normal_hints_atom):
                    if not unlock_resize(x11, dpy, wid, motif_atom):
                        break
            elif ev.type == ConfigureNotify and ev.xany.window == wid:
                if not unlock_resize(x11, dpy, wid, motif_atom):
                    break
    finally:
        x11.XCloseDisplay(dpy)
    return 0


if __name__ == "__main__":
    sys.exit(main())
