# ghoops

<p align="center">
  <img src="docs/images/hero.png" alt="ghoops iPhone screens showing Recovery, Home dials and Journal Moons" width="840">
</p>

Local-first Recovery, Strain and Sleep scores for Fitbit and Pixel Watch, encrypted on your Mac and shown on iPhone over Tailscale.

*A personal project, shared as is. Issues are read, but support isn't promised. Scores are personal estimates from [documented formulas](docs/v2/scores.md), not medical advice.*

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/images/home.png" alt="Home screen with Sleep, Recovery and Strain dials" width="240"><br><sub>Home</sub></td>
    <td align="center"><img src="docs/images/recovery.png" alt="Recovery detail screen with contributors" width="240"><br><sub>Recovery</sub></td>
    <td align="center"><img src="docs/images/trends.png" alt="30-day HRV trend chart with typical range" width="240"><br><sub>Trends</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/images/journal.png" alt="Journal Moons habit grid and Recovery impact" width="240"><br><sub>Journal Moons</sub></td>
    <td align="center"><img src="docs/images/health-monitor.png" alt="Health Monitor overnight vitals against typical ranges" width="240"><br><sub>Health Monitor</sub></td>
    <td align="center"><img src="docs/images/widgets.png" alt="Ridge Home Screen and Lock Screen widgets" width="240"><br><sub>Widgets</sub></td>
  </tr>
</table>

## Backgrounds

Change the Home background in the More tab under Appearance, Background.

<p align="center">
  <img src="docs/images/backgrounds.png" alt="Six Home backgrounds: Night ridge, Currents, Strain contours, Aurora, Recovery glow and Classic" width="840">
</p>

## What you get

- **Daily scores.** Recovery, all-day Day Strain (light movement plus workouts) and Sleep performance, computed on your Mac from your own baselines.
- **Health Monitor.** Overnight vitals compared with your typical ranges, Fitbit resting heart rate and VO2 max (Cardio Fitness).
- **Trends and review.** 7-day, 30-day, 6-month and 1-year Trends, plus Week in Review targets.
- **Journal Moons and reminders.** An 11-habit catalogue to track what moves your Recovery, and an optional bedtime reminder.
- **Workouts and editing.** Live heart-rate tracking, Live Activities, an idle-workout reminder and editing for activities and sleep.
- **Ridge widgets and profile.** Small, medium and large Home Screen widgets, Lock Screen widgets, an Apple Health Profile sheet and consistent reporting time zones.

## How it works

```mermaid
flowchart LR
    Watch["Fitbit / Pixel Watch"] --> API["Google Health API v4"]
    API --> Mac["Mac CLI (collect, encrypted store, scores, local server)"]
    Mac --> TS["Tailscale Serve (HTTPS)"]
    TS --> Phone["iPhone app and widgets"]
```

## Requirements

- A Mac with an unlocked login Keychain, Xcode 27.2, Apple's command-line tools, Go 1.27.5+ (with CGO), Python 3 and XcodeGen.
- A Fitbit or Pixel Watch linked to a personal Google account that can use Google Cloud.
- An iPhone on iOS 26 or later and an Apple ID for signing (a free Apple ID works with a rebuild every 7 days).
- Tailscale on the Mac and iPhone, signed in to the same tailnet.

## Quick start

Follow the [full installation guide](docs/install.md) for every command and troubleshooting note.

1. Set up a Google Cloud OAuth client and save `client.json` using the [Google setup guide](docs/google-setup.md).
2. Clone the repository, build and sign the Mac CLI, and verify Keychain access ([build and install](docs/install.md#build-and-install)).
3. Sign in to Google Health on the Mac ([first login](docs/install.md#first-login)).
4. Run `ghoops collect` and `ghoops schedule install` to start background collection and the local server ([background collection](docs/install.md#background-collection)).
5. Expose the loopback server inside your tailnet with Tailscale Serve ([Tailscale and pairing](docs/install.md#tailscale-and-pairing)).
6. Build and run the iPhone app from Xcode, pair with `ghoops pair` and confirm your profile ([iPhone app](docs/install.md#build-the-iphone-app) and [profile](docs/install.md#set-your-profile)).

## For AI agents

- **Reading scores.** Run `ghoops --json brief` for a local summary that reports statuses and bands by default without contacting Google. Check that `schema_version` is `3` and check `freshness.collector_stale`. When a score is empty, report its `status` and `reason`, and keep the note that scores are estimates. See the [JSON contract](docs/v2/contract.md).
- **Working in the repo.** Start with [AGENTS.md](AGENTS.md) for the directory map, build and test commands, contributor rules and spec links.

## Privacy

Health data stays on your Mac and iPhone. The Mac encrypts its store with a key held in macOS Keychain, and the local server binds to `127.0.0.1` and requires a paired device credential. See [Privacy and security](docs/privacy-security.md).

## Contributing

Open a GitHub issue with steps to reproduce and your macOS or iOS version. Use synthetic data in examples and keep `make check` green before submitting code. See [SECURITY.md](SECURITY.md) for private vulnerability reporting.

## License

MIT. See [LICENSE](LICENSE). Bundled fonts use the SIL Open Font License; their notices are in `ios/Shared/Fonts`.

ghoops is an independent project. It is not affiliated with or endorsed by WHOOP, Google or Fitbit, and their names are trademarks of their owners.
