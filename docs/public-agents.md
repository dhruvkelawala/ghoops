# AGENTS.md

## What ghoops is

ghoops is a Go CLI and SwiftUI iPhone app for personal Fitbit and Pixel Watch data. The CLI collects data from Google Health API v4 into an encrypted local store on a Mac, computes Recovery, Strain, Sleep performance, vitals and trends, and serves JSON over loopback. The iPhone app and its widgets talk to that server over Tailscale.

## Repository layout

| Path | What it holds |
| --- | --- |
| `cmd/ghoops` | Go CLI entry point |
| `internal/cli` | Command parsing and v2 commands (`collect`, `day`, `sleep`, `days`, `workouts`, `week`, `journal`, `brief`, `serve`, `pair`, `schedule`, `config`, `timezone`) |
| `internal/health`, `internal/collect`, `internal/store2` | Google Health v4 client, v2 collector and encrypted v2 store (`records-v2.enc`) |
| `internal/score`, `internal/v2report` | Pure score engine and schema-3 JSON response builders |
| `internal/serve`, `internal/pairing`, `internal/schedule`, `internal/config`, `internal/activities`, `internal/journal`, `internal/zone` | Loopback HTTP API, bearer pairing, LaunchAgents, score config, activity/sleep edits, journal and reporting time zone |
| `internal/auth`, `internal/secure`, `internal/cache`, `internal/report` | OAuth, macOS Keychain bridge, v1 store and v1 reports |
| `ios/project.yml`, `ios/project-simulator.yml` | XcodeGen specs for device and Simulator builds (`.xcodeproj` is generated and gitignored) |
| `ios/GHealthCore` | Swift package with models, API client, cache, pairing and Debug fixtures |
| `ios/GHealth`, `ios/Shared`, `ios/GHealthWidgets` | iPhone screens and components, shared dials and theme tokens, and Ridge widgets |
| `ios/GHealthUITests` | XCUITests driven by `-GHealthFixture <set>` and `-GHealthWidgetPreview <set>` launch arguments |
| `fixtures/v2/` | Synthetic stores, golden JSON responses, score vectors and SwiftUI preview fixtures |
| `scripts/` | Smoke tests, `goop_lint.py`, widget font generator, install and signing helpers |
| `docs/install.md`, `docs/google-setup.md`, `docs/privacy-security.md` | Setup, Google Cloud OAuth and security documentation |
| `docs/v2/` | Core backend and app specs (`data.md`, `scores.md`, `contract.md`, `app.md`) |
| `docs/goop/` | iPhone UI and feature specs (`spec.md` and `*-spec.md`) |
| `DESIGN.md` | iPhone design system, tokens and visual rules; read it before any iOS UI change |

## Build and test

```sh
make check          # fmt-check, vet, Go tests, race detector, script tests, build, smoke, goop-lint, widget-fonts
make ios-core-test  # Swift package tests in ios/GHealthCore
make ios-build      # Generate Simulator Xcode project and build the iPhone app and widgets
```

For full Simulator UI tests, create a disposable Simulator and pass its UDID to `make ios-test IOS_DESTINATION="platform=iOS Simulator,id=<udid>"`. `testBackgroundRefreshProbe` skips on the Simulator by design.

Test the CLI with `.build/ghoops --state-dir <temp dir>`, fixtures and `httptest` stubs. Do not run tests against a live store, port 8787 or a real Google Health account.

## Contributor rules

- **Synthetic data only.** Never commit real health values, OAuth codes or tokens, pairing links, QR codes, bearer credentials, personal machine names or Apple Team IDs. Every fixture file uses synthetic data, as documented in [fixtures/v2/README.md](fixtures/v2/README.md).
- **The app never hard-codes score-engine numbers.** Every band edge, zone edge, formula constant, window length and minimum count used by `internal/score` comes from the Mac in `score_constants` or beside the score. When a field is absent, the app displays `—` or omits the sentence rather than falling back to a local copy. The same rule applies to `status.edit_limits` and `status.profile`. `scripts/goop_lint.py` and `EngineNumberTests` enforce this; see [docs/goop/engine-numbers-spec.md](docs/goop/engine-numbers-spec.md), [docs/goop/edit-limits-spec.md](docs/goop/edit-limits-spec.md) and [docs/goop/onboarding-spec.md](docs/goop/onboarding-spec.md).
- **Specs win over code.** Read the relevant spec before changing behavior, and update the spec when changing a contract.
- **Keep `make check` green.** Run `make check` before pushing any Go, script or fixture change, and run `make ios-core-test` before pushing any `ios/` or `fixtures/` change.

## Where the specs are

- [docs/v2/data.md](docs/v2/data.md): Google Health v4 streams, encrypted store format and collection coverage.
- [docs/v2/scores.md](docs/v2/scores.md): Recovery, Strain, Sleep performance, vitals, VO2 max and baseline math.
- [docs/v2/contract.md](docs/v2/contract.md): schema-3 CLI and HTTP JSON envelopes, error codes and `brief` contract.
- [docs/v2/app.md](docs/v2/app.md): iOS targets, Make targets, caching, offline behavior and fixture sets.
- [docs/goop/spec.md](docs/goop/spec.md) and `docs/goop/*-spec.md`: iPhone screens, components, editing, Journal Moons, widgets and feature contracts.
- [DESIGN.md](DESIGN.md): color tokens, typography scale, spacing and named UI rules.

## Reading scores from an assistant

Run `ghoops --json brief` to read a local summary without contacting Google Health:

```sh
ghoops --json brief
ghoops --json brief --include-values
ghoops --json brief --part evening
ghoops --json brief --part week
```

Follow the [JSON contract](docs/v2/contract.md) when interpreting the output:

- Verify `schema_version` is `3` before reading fields.
- Check `freshness.collector_stale` and `freshness.device_stale`, and say when data is stale.
- By default `brief` returns statuses and bands without raw measurements; pass `--include-values` only when the user asks for numbers.
- When a score is empty or null, report its `status` and `reason` (for example `calibrating`, `insufficient_baseline` or `no_sleep`) instead of guessing a number.
- Never assume the journal is present in `brief`; `brief` excludes private journal answers by design.
- Keep the response's `note` stating that scores are personal estimates, not medical advice.
