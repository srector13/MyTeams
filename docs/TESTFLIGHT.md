# TestFlight: an open link anyone can install from

`.github/workflows/testflight.yml` ("Upload to TestFlight") signs the app for
the App Store and uploads it to App Store Connect. From there a **public
link** lets anyone install it through the TestFlight app: up to 10,000
people, with no device registration and no adding testers one by one.

The workflow has not been run yet. Its first run is its test; see
"If the first run fails" below.

## One-time setup (yours to do)

1. **Apple Developer Program.** The team `68L4YU8U89` must be a paid
   membership ($99/year).

2. **The app record.** In [App Store Connect](https://appstoreconnect.apple.com)
   → Apps → **+** → New App: platform iOS, bundle ID
   `PolarReailty.Hawk-Nation`, any SKU. If the bundle ID isn't offered,
   register it first under Certificates, Identifiers & Profiles →
   Identifiers, with **App Groups**, **iCloud** (key-value storage) and
   **Time Sensitive Notifications** ticked, and register
   `PolarReailty.Hawk-Nation.myTeamWidget` with **App Groups**. Both use the
   group `group.PolarReailty.Hawk-Nation`.

3. **An API key.** App Store Connect → Users and Access → Integrations →
   App Store Connect API → **+**. Give it the **Admin** role. Download the
   `.p8` file (it can be downloaded once) and note the Key ID and the Issuer
   ID shown on that page.

4. **Three repository secrets.** GitHub → the repository → Settings →
   Secrets and variables → Actions → New repository secret:

   | Secret | Value |
   |---|---|
   | `ASC_KEY_ID` | the Key ID |
   | `ASC_ISSUER_ID` | the Issuer ID |
   | `ASC_KEY_P8_BASE64` | the `.p8` file, base64-encoded: `base64 -i AuthKey_XXXX.p8 \| pbcopy` on a Mac. Pasting the file's text as it is also works. |

   No certificate or provisioning profile is stored: Apple signs the build
   in the cloud with the key.

## Each upload

1. GitHub → Actions → **Upload to TestFlight** → Run workflow. Pick the
   branch. Leave the inputs as they are.
2. About 20 minutes later the run finishes; the build shows under the app's
   **TestFlight** tab once Apple has processed it (up to half an hour more).

The version is the project's (`MARKETING_VERSION`, 2.0.0 today) unless you
type another; the build number is the time of the run, so each upload's is
higher than the last.

## Opening it to people (once, after the first build is up)

1. TestFlight tab → **Test Information**: a description of the app, a
   feedback email, and the privacy policy address. The policy is
   `site/privacy.html`, published with the site by GitHub Pages
   (`.github/workflows/pages.yml`, on pushes to `main`); the address is the
   site's, followed by `privacy.html`.
2. External Testing → **+** → name a group → add the build. This sends the
   build to Apple's beta review, usually a day or so the first time.
3. Once approved, open the group → **Public Link** → Enable. Share that
   link. Later builds added to the group are reviewed automatically and
   reach the same testers.

A build can be installed for 90 days after it is uploaded; upload a new one
before then to keep the link alive.

## What beta review may object to

- **Team names, logos and data.** They are other people's trademarks and
  ESPN's data. The app says so (Settings → About → Legal & Privacy) and
  claims no affiliation, but Apple can still refuse an app for using them
  without permission.
- **Nothing else known.** The app has no accounts, ads, tracking or
  purchases, and declares that it uses no encryption of its own.

If it is refused, the Feather and ad hoc routes in `CIOSIGNING.md` still
work, and internal testing (people added to your App Store Connect team, up
to 100) needs no review.

## If the first run fails

The run keeps its logs in the `testflight-logs-<run#>` artifact.

- **At "Check the API key secrets":** a secret is missing or misnamed.
- **At the archive or the export:** by default the run archives ad hoc (which
  creates nothing on your account) and, if that can't be exported, archives
  again with automatic signing. Automatic signing creates an Apple
  Development certificate on the account each run, marked "Created via
  API"; revoke old ones under Certificates, Identifiers & Profiles if they
  pile up. If both fail, `export-*.log` names the cause: usually the key's
  role (it must be Admin), or a capability missing from an App ID (step 2).
- **"App Store Connect refused the upload":** the export log lists Apple's
  reasons by ITMS code. One to expect is the team icons
  (`TeamIcon-*.appiconset`), which ship at the Home Screen's sizes only; if
  Apple asks for more sizes, `scripts/app-icon/install.py` is where they
  are made.

To see that signing works without sending anything to Apple, untick
**upload**: the signed `.ipa` is kept as an artifact instead.
