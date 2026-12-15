#!/usr/bin/python3
"""Minimal MPRIS player for testing the dock's media widget.

Usage: fake-mpris.py DESKTOP_ENTRY ART_URL
"""
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

XML = """
<node>
  <interface name="org.mpris.MediaPlayer2">
    <property name="Identity" type="s" access="read"/>
    <property name="DesktopEntry" type="s" access="read"/>
    <property name="CanQuit" type="b" access="read"/>
    <property name="CanRaise" type="b" access="read"/>
    <property name="HasTrackList" type="b" access="read"/>
    <property name="SupportedUriSchemes" type="as" access="read"/>
    <property name="SupportedMimeTypes" type="as" access="read"/>
  </interface>
  <interface name="org.mpris.MediaPlayer2.Player">
    <method name="Next"/>
    <method name="Previous"/>
    <method name="PlayPause"/>
    <method name="Play"/>
    <method name="Pause"/>
    <method name="Stop"/>
    <property name="PlaybackStatus" type="s" access="read"/>
    <property name="Metadata" type="a{sv}" access="read"/>
    <property name="CanControl" type="b" access="read"/>
    <property name="CanPlay" type="b" access="read"/>
    <property name="CanPause" type="b" access="read"/>
    <property name="CanGoNext" type="b" access="read"/>
    <property name="CanGoPrevious" type="b" access="read"/>
    <property name="CanSeek" type="b" access="read"/>
    <property name="Position" type="x" access="read"/>
  </interface>
</node>
"""

entry, art = sys.argv[1], sys.argv[2]
state = {"status": "Playing", "track": 1}


def metadata():
    return GLib.Variant("a{sv}", {
        "mpris:trackid": GLib.Variant("o", "/track/%d" % state["track"]),
        "mpris:artUrl": GLib.Variant("s", art),
        "xesam:title": GLib.Variant("s", "Track %d" % state["track"]),
        "xesam:artist": GLib.Variant("as", ["Test Artist"]),
    })


def props(iface):
    if iface == "org.mpris.MediaPlayer2":
        return {
            "Identity": GLib.Variant("s", "Fake Player"),
            "DesktopEntry": GLib.Variant("s", entry),
            "CanQuit": GLib.Variant("b", False),
            "CanRaise": GLib.Variant("b", False),
            "HasTrackList": GLib.Variant("b", False),
            "SupportedUriSchemes": GLib.Variant("as", []),
            "SupportedMimeTypes": GLib.Variant("as", []),
        }
    return {
        "PlaybackStatus": GLib.Variant("s", state["status"]),
        "Metadata": metadata(),
        "CanControl": GLib.Variant("b", True),
        "CanPlay": GLib.Variant("b", True),
        "CanPause": GLib.Variant("b", True),
        "CanGoNext": GLib.Variant("b", True),
        "CanGoPrevious": GLib.Variant("b", True),
        "CanSeek": GLib.Variant("b", False),
        "Position": GLib.Variant("x", 0),
    }


def changed(conn):
    conn.emit_signal(None, "/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties",
                     "PropertiesChanged",
                     GLib.Variant("(sa{sv}as)", ("org.mpris.MediaPlayer2.Player", props("player"), [])))


def on_call(conn, sender, path, iface, method, params, invocation):
    print("call", method, flush=True)
    if method == "PlayPause":
        state["status"] = "Paused" if state["status"] == "Playing" else "Playing"
    elif method == "Play":
        state["status"] = "Playing"
    elif method in ("Pause", "Stop"):
        state["status"] = "Paused"
    elif method == "Next":
        state["track"] += 1
    elif method == "Previous":
        state["track"] = max(1, state["track"] - 1)
    invocation.return_value(None)
    changed(conn)


def on_get(conn, sender, path, iface, name):
    return props(iface)[name]


def on_acquired(conn, name):
    node = Gio.DBusNodeInfo.new_for_xml(XML)
    for iface in node.interfaces:
        conn.register_object("/org/mpris/MediaPlayer2", iface, on_call, on_get, None)


Gio.bus_own_name(Gio.BusType.SESSION, "org.mpris.MediaPlayer2.fakeplayer",
                 Gio.BusNameOwnerFlags.NONE, on_acquired, None, None)
GLib.MainLoop().run()
