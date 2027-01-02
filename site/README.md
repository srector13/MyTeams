# myTeams site

The GitHub Pages site for myTeams: `index.html` and `privacy.html`, each with
inline CSS. No build step, no JavaScript, nothing loaded from outside `site/`.

`index.html`, top to bottom: bar, hero, leagues and promises, one section per
feature (Home, team pages, game sheet, players, standings, search, themes),
the "Also inside" tiles, iPad, download, footer.

It borrows the app's design rules: spacing on an 8 px grid, nested radii
(48, 32, 16), one type scale, glass panes with a lit top edge, and a glow
behind each feature in the colour of the team on screen. Colours stay on the
blue side of blue.

## Images

Everything under `screenshots/`, `assets/brand/` and `assets/team-icons/` is
generated, then committed:

    python3 scripts/site/make-assets.py <checkout of claude/revamp-shots-out>

The script's `SHOTS` table maps each site image to a screenshot from the GUI
audit run (`.github/workflows/gui-audit-screenshots.yml`), so a new run
refreshes the site by running it again. Phone shots are 660 px wide WebP,
iPad shots 1680 px. The app icon and team icons come from the asset catalog.

`assets/og.jpg` is the link preview: open `scripts/site/og.html` in a
1200 x 630 window and capture it as a JPEG.

## Deployment

`.github/workflows/pages.yml` publishes `site/` to GitHub Pages on every push
to `main` that touches `site/**` (or by hand via workflow_dispatch). The repo's
Pages source must be set to "GitHub Actions".
