#!/usr/bin/env python3
"""Builds the site's images from the app's own art and screenshot runs.

    python3 scripts/site/make-assets.py SHOTS [SHOTS ...]

Each SHOTS is a checkout of the screenshot run's output branch
(`claude/revamp-shots-out`): one folder per simulator slot (`iphone`,
`iphone-b`, `ipad`), each holding `<run>__<nn>-<name>.png`. A shot missing
from the first checkout is looked for in the next, so an older run can fill
in for a slot that a newer one lost.

Writes WebP into `site/screenshots/` and the icons into `site/assets/`.
Nothing here runs when the site is published: the results are committed.
"""
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SITE = ROOT / "site"
CATALOG = ROOT / "Hawk Nation" / "Resources" / "Assets.xcassets"

# site name: (slot, screenshot, width in pixels)
PHONE, PAD = 660, 1680
SHOTS = {
    "home": ("iphone", "11-home-dark__01-home-top", PHONE),
    "home-light": ("iphone", "11-home-light__01-home-top", PHONE),
    "leagues": ("iphone", "14-leagues-dark__08-home-leagues-week", PHONE),
    "team-chiefs": ("iphone-b", "04-live-dark-2-chiefs__01-team2-top", PHONE),
    "team-jayhawks": ("iphone-b", "04-live-dark-1-ku__01-team1-top", PHONE),
    "team-royals": ("iphone-b", "04-live-dark-3-royals__01-team3-top", PHONE),
    "team-sporting": ("iphone-b", "04-live-dark-4-skc__01-team4-top", PHONE),
    "team-jayhawks-light": ("iphone", "03-live-light-1-ku__01-team1-top", PHONE),
    "game": ("iphone-b", "04-live-dark-2-chiefs__04-team2-game-final-medium", PHONE),
    "game-stats": ("iphone-b", "04-live-dark-2-chiefs__06-team2-game-final-scroll1", PHONE),
    "player": ("iphone", "12-players-dark__02-team1-player1", PHONE),
    "player-2": ("iphone", "12-players-dark__21-team2-player1", PHONE),
    "standings": ("iphone", "15-crests-light__08-standings-team2-overall", PHONE),
    "standings-league": ("iphone", "15-crests-light__09-standings-team2-overall-sheet", PHONE),
    "search": ("iphone", "14-search-dark__01-search-root", PHONE),
    "tags": ("iphone-b", "16-tags-dark__01-home-top", PHONE),
    "themes": ("iphone-b", "10-theme__01-settings-theme", PHONE),
    "team-icons": ("iphone-b", "10-theme__09-team-icons-all", PHONE),
    "ipad-home": ("ipad", "11-home-dark__01-home-top", PAD),
    "ipad-team": ("ipad", "03-live-light-2-chiefs__01-team2-top", PAD),
}

# Team icons shown in a row: field and arch colours, as the catalog names them.
TEAM_ICONS = [
    "0051BA-E8000D", "E31837-FFB612", "004687-7AB2DD", "002A5C-A7C6ED",
    "002A5C-69BE28", "00B140-000000", "E30526-FFFFFF", "00274C-FFCB05",
    "008E97-FC4C02", "204E32-FFB612", "FB4F14-000000", "0076B6-BBBBBB",
]


def fit(image, width):
    height = round(image.height * width / image.width)
    return image.convert("RGB").resize((width, height), Image.LANCZOS)


def main(checkouts):
    if not checkouts:
        sys.exit(__doc__)
    shots = SITE / "screenshots"
    shots.mkdir(parents=True, exist_ok=True)
    missing = []
    for name, (slot, shot, width) in SHOTS.items():
        found = next((p for c in checkouts if (p := Path(c) / slot / f"{shot}.png").exists()), None)
        if found is None:
            missing.append(f"{slot}/{shot}")
            continue
        fit(Image.open(found), width).save(shots / f"{name}.webp", "WEBP", quality=82, method=6)

    brand = SITE / "assets" / "brand"
    brand.mkdir(parents=True, exist_ok=True)
    icon = Image.open(CATALOG / "AppIcon.appiconset" / "AppIcon-light-1024.png")
    fit(icon, 512).save(brand / "icon-512.png", optimize=True)
    fit(icon, 180).save(brand / "icon-180.png", optimize=True)
    fit(icon, 64).save(brand / "icon-64.png", optimize=True)

    icons = SITE / "assets" / "team-icons"
    icons.mkdir(parents=True, exist_ok=True)
    for pair in TEAM_ICONS:
        source = CATALOG / f"TeamIcon-{pair}.appiconset" / "180.png"
        fit(Image.open(source), 144).save(icons / f"{pair}.webp", "WEBP", quality=90, method=6)

    if missing:
        sys.exit("missing: " + ", ".join(missing))


if __name__ == "__main__":
    main(sys.argv[1:])
