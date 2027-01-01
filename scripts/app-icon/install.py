#!/usr/bin/env python3
"""Installs the rendered app icons into the project.

    node scripts/app-icon/generate.js themes /tmp/icons/themes
    node scripts/app-icon/generate.js teams  /tmp/icons/teams scripts/app-icon/team-looks.json
    python3 scripts/app-icon/install.py /tmp/icons/themes /tmp/icons/teams

Writes, from the repository root:
  * every theme's AppIcon set (light, dark, tinted, 1024 px) and the theme
    picker's previews (`myTeams-icon-<theme>-<scheme>`, 360 px);
  * one `TeamIcon-<FIELD>-<LANES>` set per pair in team-looks.json, at the
    four sizes the Home Screen draws (no 1024 px image: that one alone
    costs more of the app's size than the other four together);
  * the alternate icons in Info.plist and in the project's
    ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES;
  * `TeamIcon.looks` in BrandTheme.swift, between its BEGIN and END marks.
"""
import json, os, re, shutil, sys
from PIL import Image

themes_dir, teams_dir = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = "Hawk Nation/Resources/Assets.xcassets"
THEMES = ["classic", "cobalt", "sky", "teal", "green", "gold", "orange", "red", "pink", "purple", "graphite"]
LOOKS = [tuple(p) for p in json.load(open(os.path.join(HERE, "team-looks.json")))]
INFO = {"author": "xcode", "version": 1}


def write_json(path, value):
    with open(path, "w") as f:
        json.dump(value, f, indent=2)
        f.write("\n")


def save(src, dest, size=None):
    image = Image.open(src).convert("RGB")
    assert image.size == (1024, 1024), src
    if size:
        image = image.resize((size, size), Image.LANCZOS)
    image.save(dest, optimize=True)


# Themes: one 1024 px image per appearance.
for theme in THEMES:
    if theme == "classic":
        folder, names = f"{ASSETS}/AppIcon.appiconset", ("AppIcon-light-1024.png", "AppIcon-dark-1024.png", "AppIcon-tinted-1024.png")
    else:
        folder, names = f"{ASSETS}/AppIcon-{theme.capitalize()}.appiconset", ("light.png", "dark.png", "tinted.png")
    images = []
    for mode, name in zip(("light", "dark", "tinted"), names):
        save(f"{themes_dir}/{theme}-{mode}.png", f"{folder}/{name}")
        entry = {}
        if mode != "light":
            entry["appearances"] = [{"appearance": "luminosity", "value": mode}]
        entry.update({"filename": name, "idiom": "universal", "platform": "ios", "size": "1024x1024"})
        images.append(entry)
    write_json(f"{folder}/Contents.json", {"images": images, "info": INFO})
    for mode in ("light", "dark"):
        save(f"{themes_dir}/{theme}-{mode}.png", f"{ASSETS}/myTeams-icon-{theme}-{mode}.imageset/myTeams-icon-{theme}-{mode}.png", 360)

# Team icons: the Home Screen's sizes only.
SIZES = [("iphone", "2x", "60x60", 120), ("iphone", "3x", "60x60", 180), ("ipad", "2x", "76x76", 152), ("ipad", "2x", "83.5x83.5", 167)]
for entry in os.listdir(ASSETS):
    if entry.startswith("TeamIcon-") and entry.endswith(".appiconset"):
        shutil.rmtree(f"{ASSETS}/{entry}")
team_names = []
for field, lanes in LOOKS:
    name = f"TeamIcon-{field}-{lanes}"
    team_names.append(name)
    folder = f"{ASSETS}/{name}.appiconset"
    os.makedirs(folder)
    images = []
    for idiom, scale, size, pixels in SIZES:
        save(f"{teams_dir}/{field}-{lanes}.png", f"{folder}/{pixels}.png", pixels)
        images.append({"filename": f"{pixels}.png", "idiom": idiom, "scale": scale, "size": size})
    write_json(f"{folder}/Contents.json", {"images": images, "info": INFO})

theme_names = [f"AppIcon-{t.capitalize()}" for t in THEMES if t != "classic"]
alternates = theme_names + team_names

# Info.plist: both CFBundleAlternateIcons dictionaries, rewritten whole.
plist_path = "Hawk Nation/Info.plist"
plist = open(plist_path).read()
block = "\t\t<key>CFBundleAlternateIcons</key>\n\t\t<dict>\n" + "".join(
    f"\t\t\t<key>{n}</key>\n\t\t\t<dict>\n\t\t\t\t<key>CFBundleIconName</key>\n\t\t\t\t<string>{n}</string>\n\t\t\t</dict>\n" for n in alternates
) + "\t\t</dict>\n"
plist, count = re.subn(r"\t\t<key>CFBundleAlternateIcons</key>\n\t\t<dict>\n.*?\n\t\t</dict>\n(?=\t\t<key>CFBundlePrimaryIcon</key>)", lambda _: block, plist, flags=re.S)
assert count == 2, count
open(plist_path, "w").write(plist)

# The project: the names the asset catalog compiler includes.
project_path = "myTeams.xcodeproj/project.pbxproj"
project = open(project_path).read()
project, count = re.subn(r'ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES = "[^"]*";', lambda _: f'ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES = "{" ".join(alternates)}";', project)
assert count == 2, count
open(project_path, "w").write(project)

# Swift: the table the app matches a team's colours against.
swift_path = "Hawk Nation/Classes/BrandTheme.swift"
swift = open(swift_path).read()
rows = "".join(f'        Look(field: "{f}", lanes: "{l}"),\n' for f, l in LOOKS)
swift, count = re.subn(r"(        // BEGIN LOOKS[^\n]*\n).*?(        // END LOOKS)", lambda m: m.group(1) + rows + m.group(2), swift, flags=re.S)
assert count == 1, "No LOOKS marks in BrandTheme.swift"
open(swift_path, "w").write(swift)
print(f"{len(THEMES)} themes, {len(team_names)} team icons")
