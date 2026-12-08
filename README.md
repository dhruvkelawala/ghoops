# ghoops

This is an early release. So far, only the author runs ghoops.

ghoops collects Fitbit and Pixel Watch data through the Google Health API and stores it encrypted on your Mac. The Mac estimates Recovery, Strain and Sleep performance from that data. An iPhone app and its widgets show your scores over Tailscale. The scores are estimates for personal use. [How scores are calculated](docs/v2/scores.md)

## What it includes

- **Daily scores:** Recovery, all-day Day Strain (counting light movement as well as workouts) and Sleep performance, computed on your Mac from your own baselines.
- **Health Monitor:** overnight vitals against your typical ranges, Fitbit resting heart rate and VO2 max (Cardio Fitness).
- **Trends and review:** 7-day, 30-day, 6-month and 1-year Trends, plus Week in Review.
- **Journal and reminders:** the Journal Moons sheet with an 11-habit catalogue to see what moves your Recovery, and an optional bedtime reminder.
- **Workouts and editing:** live heart-rate tracking, Live Activities, an idle-workout reminder ("Still working out?") and editing for activities and sleep.
- **Widgets:** small, medium and large Home Screen widgets and Lock Screen widgets in the Ridge style.
- **Profile and time zones:** a first-run Profile sheet that can read your year of birth and sex from Apple Health, and reporting time zones kept consistent across your Mac and iPhone.

## Requirements

- A Mac with an unlocked login Keychain, Xcode 27.2 and Apple's command-line tools.
- Go 1.27.4 or later with CGO, Python 3 and XcodeGen. Put `go`, `python3` and `xcodegen` on your PATH.
- A Fitbit or Pixel Watch linked to a personal Google account that you can use with Google Cloud.
- An iPhone on iOS 26 or later and an Apple ID for signing. A free Apple ID works with a rebuild and reinstall every 7 days.
- Tailscale on the Mac and iPhone, signed in to the same tailnet.

Clone the repository on your Mac.

```sh
git clone https://github.com/dhruvkelawala/ghoops.git ghoops
cd ghoops
```

## Google setup

Create the Google Cloud project, configure OAuth and save the client JSON before signing in. [Google setup guide](docs/google-setup.md)

## Build and install

In Xcode, open **Settings → Accounts** and add your Apple ID. If you need a code-signing identity, select your team and create an **Apple Development** certificate in **Manage Certificates**.

Run these commands in the checkout. Replace `<signing identity>` with the certificate hash from the first command.

```sh
security find-identity -v -p codesigning
make SIGN_IDENTITY='<signing identity>' install
export PATH="$HOME/.local/bin:$PATH"
ghoops version
ghoops doctor --keychain-test
```

The installer runs the fixture checks and signs `~/.local/bin/ghealth`. It creates the `ghoops` command as a symlink. For updates, pull the latest changes and run the install again with the same identity so Keychain access keeps working. Add the PATH line to your shell startup file if you want to run `ghoops` in new terminals.

## First login

```sh
ghoops auth login --client-file "$HOME/.config/ghealth/client.json"
ghoops auth status
```

Approve access in the browser on the same Mac. The callback returns to the CLI, which stores your tokens in Keychain. `ghoops auth status` checks the local credentials.

## Background collection

```sh
ghoops collect
ghoops schedule install
ghoops schedule status
```

The first collect uses the time zone in your Google Health settings. If Google cannot provide a zone, run `ghoops timezone set <Area/City>` before collecting. Use `ghoops timezone show` to check the store's setting.

The schedule starts the local server and runs collection at login and every 30 minutes while your Mac is awake and you are logged in. After a reboot, log in to resume collection.

## Tailscale and pairing

Run this on the Mac. It lets your iPhone reach the local server over HTTPS within your tailnet. Use Tailscale Serve and keep Funnel off.

```sh
tailscale serve --bg --https=8787 http://127.0.0.1:8787
```

Build the iPhone app before requesting a pairing code. Each code expires after five minutes.

## Build the iPhone app

Create `~/.config/ghealth/ios-identity` with your Team ID, a unique bundle ID prefix and an App Group, one `KEY=value` per line. Leave `.app` off the prefix: the app, widget and UI test bundle IDs add `.app`, `.app.widgets` and `.app.uitests`. The App Group starts with `group.`. To keep the file somewhere else, set `GHOOPS_IOS_IDENTITY` to its path. `make ios-project` reports a missing file or key. [iPhone build targets](docs/v2/app.md#22-make-targets-repo-root-makefile)

```ini
TEAM_ID=<Team ID>
BUNDLE_ID_PREFIX=<bundle ID prefix>
APP_GROUP=group.<bundle ID prefix>
```

```sh
make ios-project
open ios/GHealth.xcodeproj
```

In Xcode, use automatic signing with your team for the app and widgets. The app target (`<bundle ID prefix>.app`) uses the **HealthKit**, **App Groups** and **Keychain Sharing** capabilities; HealthKit is read-only for date of birth and sex on the Profile sheet. The widget target (`<bundle ID prefix>.app.widgets`) uses **App Groups** and **Keychain Sharing** only. Automatic signing registers these capabilities on your App ID for both free Apple IDs and paid Apple Developer Program accounts. If you manage App IDs or provisioning profiles manually, enable **HealthKit** and **App Groups** on `<bundle ID prefix>.app` before building. If you built ghoops before HealthKit was added, rebuild from Xcode with automatic signing so Xcode updates your App ID and profile.

Connect your iPhone, select it as the destination for the **GHealth** scheme and click **Run**. Enable Developer Mode on the iPhone if prompted.

Run `ghoops pair` on the Mac. In ghoops on the iPhone, tap **Scan Code** and scan the QR, or paste the line printed below it. Check the address, then tap **Pair with this address**. When the six-digit code matches on both screens, type `y` on the Mac. Today loads your available scores.

Use **More › Pair Again** to pair an already paired iPhone. On the Mac, `ghoops pair devices` lists pairings and `ghoops pair revoke <device-id>` removes one. You can add ghoops widgets from the iPhone's widget gallery.

**More › Unpair** clears the phone's saved scores and pairing. If workouts are waiting for the host, you can keep or delete them. Kept workouts wait until you pair with that host again.

## Set your profile

The first time ghoops opens after pairing, it shows a **Profile** sheet over Today. It asks for two things: your sex, which picks the baselines Strain and VO2 max use, and your year of birth, which sets your estimated maximum heart rate. **Fill from Apple Health** can fill both if you allow it. ghoops sends only your sex and the year to your host. Under them, the sheet shows the maximum heart rate and base sleep need your host works out. You can replace either with your own value. Tap **Save profile** to keep it. To change it later, open **More › You › Profile**.

You can also set the same values on the host. Replace each `<…>` with your value.

```sh
ghoops config set sex '<female|male|not_stated>'
ghoops config set birth_year '<year>'
ghoops config set max_hr_override_bpm '<bpm>'
ghoops config set sleep_base_need_minutes '<minutes>'
```

Until you set your sex, Strain uses the male-derived TRIMP profile `banister_b192`. Run `ghoops config set trimp_profile banister_b167` to change that fallback; a sex you set takes priority over it.

## If sign-in stops

If collection reports an authorization error such as `invalid_grant`, sign in again with the same account. Your collected data stays on disk.

```sh
ghoops auth login --client-file "$HOME/.config/ghealth/client.json"
ghoops collect
```

## Known limits

- The Mac and iPhone show dates and clock times in your store's reporting time zone (set on first collect or with `ghoops timezone set <Area/City>`), so your history stays fixed when you travel. If Google Health reports a different zone, **More** shows a notice.
- Google OAuth Testing mode may require `ghoops auth login` again as often as once a week. Your collected data stays on disk.
- With a free Apple ID, rebuild and reinstall the app from Xcode every 7 days. The paid Apple Developer Program removes the weekly rebuild.
- ghoops supports one Google account per Mac.
- Some scores show **Calibrating** until ghoops has collected enough nights.

## Assistants

Use `ghoops --json brief` for a local summary. It reports statuses and bands by default. Check for schema version 3 and `freshness.collector_stale`. When a score is empty, report its status and reason. Include the response's note that the scores are estimates. [JSON contract](docs/v2/contract.md)

## Privacy

Health data stays on your Mac and iPhone. The Mac encrypts the store with a key in Keychain. The local server listens on loopback and requires a paired device credential for health data. [Privacy and security](docs/privacy-security.md)

## Contributing

Open a GitHub issue to discuss a change or report a bug. Include the steps to reproduce it and your macOS or iOS version. Use synthetic data in examples and run `make check` before submitting code. [Private vulnerability reporting](SECURITY.md)

## License

MIT. See [LICENSE](LICENSE). The bundled fonts use the SIL Open Font License; their notices are in `ios/Shared/Fonts`.

ghoops is an independent project. It is not affiliated with or endorsed by WHOOP, Google or Fitbit, and their names are trademarks of their owners.
