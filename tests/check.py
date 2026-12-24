#!/usr/bin/env python3
"""Checks that every string has a Polish translation, own or borrowed from KDE, and tests AppUnit.js."""
import gettext
import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OWN = gettext.GNUTranslations(next((ROOT / "package/contents/locale/pl").rglob("*.mo")).open("rb"))
STRING = r'"((?:[^"\\]|\\.)*)"'
CALL = re.compile(r"\bi18n(d?)(c?)\(((?:\s*" + STRING + r"\s*,?)+)\)")

failures = 0
used = set()
for path in sorted((ROOT / "package").rglob("*.qml")):
    text = path.read_text()
    calls = list(CALL.finditer(text))
    assert len(calls) == len(re.findall(r"\bi18n\w*\(", text)), f"{path.name}: a call this test cannot read"
    for has_domain, has_context, arguments, _ in (call.groups() for call in calls):
        parts = [json.loads(f'"{part}"') for part in re.findall(STRING, arguments)]
        domain = parts.pop(0) if has_domain else None
        context = parts.pop(0) if has_context else None
        message = parts[0]
        catalog = gettext.translation(domain, "/usr/share/locale", ["pl"]) if domain else OWN
        key = f"{context}\x04{message}" if context else message
        used |= set() if domain else {key}
        if key not in catalog._catalog:
            failures += 1
            print(f"{path.name}: no Polish text for {(domain, context, message)}")
unused = set(OWN._catalog) - used - {""}
assert not unused, f"unused in pl.po: {unused}"

SCRIPT = (ROOT / "package/contents/ui/AppUnit.js").read_text().replace(".pragma library", "") + r"""
const cases = [
    ["app-org.kde.dolphin-1234.scope", "org.kde.dolphin", true],
    ["app-org.kde.dolphin@a1b2.service", "org.kde.dolphin.desktop", true],
    ["app-gnome-org.gnome.Nautilus-99.scope", "org.gnome.Nautilus", true],
    ["app-visual\\x2dstudio\\x2dcode@1.service", "visual-studio-code", true],
    ["app-org.kde.konsole-1234.scope", "org.kde.kwrite", false],
    ["app-org.kde.konsole-1234.scope", "konsole", false],
    ["app-org.kde.konsole-1234.scope", "", false],
    ["session-2.scope", "org.kde.dolphin", false],
    ["plasma-plasmashell.service", "org.kde.plasmashell", false],
];
for (const [unit, app, expected] of cases) {
    if (belongsTo(unit, app) !== expected) throw new Error(unit + " " + app);
}
if (nameFromPath("/org/freedesktop/systemd1/unit/app_2dorg_2ekde_5cx2d_401_2eservice") !== "app-org.kde\\x2d@1.service") throw new Error("path");
"""
subprocess.run(["node", "-e", SCRIPT], check=True)
sys.exit(f"{failures} strings without Polish text" if failures else None)
