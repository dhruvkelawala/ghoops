# ghoops: profile onboarding (issue #32)

Status: reworked 2026-12-02 for direction B (P15), the lead's calls (P16), stored sex (P14) and the host's name (host-name-spec.md), against `main` at `9fb25d7e`. Waits for the lead's review of P17 to P22 and the conflicts at the end. First written 2026-11-22 against `09fe785`. The build plan is [onboarding-plan.md](onboarding-plan.md). The design is direction B of [onboarding-critique.md](onboarding-critique.md): [mockups/onboarding-v2.html](mockups/onboarding-v2.html), `mockups/screens/onboarding-v2-b.png` and the panels `screenshots/onboarding-v2/b-*.png`.

The owner's requirement (issue #1, comment of 2026-11-18): an onboarding screen sets the profile inputs the score engine needs, reading them from Apple Health where the person allows it or taking manual input. Today those inputs come from the Fitbit profile or from `ghoops config set` on the host, and a new person never sees them. MORE shows three of them read-only, one as a raw enum name.

This spec adds one PROFILE sheet. It asks two things a person knows about themselves, sex (for baselines) and year of birth, with Apple Health as an optional way to fill them. Underneath, it shows the two values the host works out, maximum heart rate and base sleep need, and lets the person override them. Each row names where its value came from. The host keeps every value, default and limit; the phone keeps none.

## 0. Decisions

| # | Decision | Reason |
| --- | --- | --- |
| P1 | One task sheet, `PROFILE`, with three rows. It opens once by itself, over Home, the first time a Mac reports an unconfirmed profile. MORE reopens it any time. | Oura asks height, weight, age and sex during setup and lets you edit them later under My profile ([Oura account help](https://support.ouraring.com/hc/en-us/articles/360025441234-Create-Manage-an-Oura-Account)). WHOOP keeps Birthday and "Gender / Physiological Baseline" in an editable profile ([WHOOP profile help](https://support.whoop.com/s/article/Updating-Your-Profile-Information)). Not borrowed: their multi-page setup wizards. ghoops needs three answers, and every one has a usable default. |
| P2 | The inputs are exactly what the engine reads: `trimp_profile`, the age behind the maximum heart rate (or `max_hr_override_bpm`), and `sleep_base_need_minutes`. No height, weight or sex is asked or stored. | The engine uses nothing else (scores.md §0.1, §3.3, §3.5, §4.4). The release plan says to store only what the engine needs. |
| P3 | Age is stored as a new config key, `birth_year`. The engine's age on date D is `year(D) − birth_year`. | An age typed today is wrong next year; a year of birth is not. Apple Health gives a date of birth, of which ghoops keeps only the year. Google's profile gives only an age, and stays a source. |
| P4 | Maximum heart rate follows WHOOP and Garmin: estimated from age and raised by workouts, or set by hand. The row shows the Mac's value and its source. | WHOOP estimates Max HR from age, adjusts it with recorded workout peaks and lets you set it in Heart Rate Settings ([WHOOP Max HR help](https://support.whoop.com/s/article/What-is-Max-Heart-Rate-and-How-Do-I-Adjust-It)). Garmin estimates it from the profile and offers manual entry or auto detection ([Garmin manual](https://www8.garmin.com/manuals/webhelp/forerunner45/EN-US/GUID-28038039-8D8B-4672-8412-E2E4C5A822E2.html)). ghoops already has both halves (scores.md §3.3). |
| P5 | Apple Health is read only when the person taps READ, and only two characteristics: date of birth and biological sex. Sex picks which Strain model to suggest and is then dropped. It is never sent or stored. ghoops writes nothing to Apple Health. | HealthKit's characteristics are activity move mode, biological sex, blood type, date of birth, skin type and wheelchair use ([HKCharacteristicTypeIdentifier](https://developer.apple.com/documentation/healthkit/hkcharacteristictypeidentifier)). None is a sleep goal or a maximum heart rate, so those two inputs have no Apple Health source. Oura imports age and sex from Apple Health in the same way ([Oura Apple Health help](https://support.ouraring.com/hc/en-us/articles/360025438734-Apple-Health-Integration)). |
| P6 | A denied permission and an empty field look the same: "Apple Health shared nothing". | HealthKit never tells an app whether a read was denied; denied data looks like no data ([Authorizing access to health data](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data)). |
| P7 | The Mac records a source for each input: `default`, `mac` (set with `ghoops config set`), `iphone` (chosen on the phone) or `apple_health`. Age and maximum heart rate add the sources the engine already knows (Fitbit profile, Fitbit zones, workouts). Each row shows its source as the row's note. | The owner asked to show where each value came from. The note is the Numbers-In-Rows Rule's place for "where a value comes from". |
| P8 | The Mac reports the whole profile in `status.profile`: each value, its source, its default and the range it accepts (§3.3). | The app keeps no engine numbers and no request limits (AGENTS.md hard rules; DESIGN.md The Mac's-Limits Rule). |
| P9 | One write route, `PUT /v2/profile`, replaces the four keys at once and marks the profile confirmed. It answers with the recomputed profile. It has no precondition and no offline queue: if the Mac can't be reached, the sheet stays open and says so. | One person, one Mac. The phone needs the Mac's answer anyway, because only the Mac can estimate a maximum heart rate from a new year of birth. |
| P10 | Closing the first-run sheet with × declines: nothing is written, the phone remembers it offered the sheet for this pairing, and it does not open by itself again. §6 lists the effect of each skipped input. | A decline must stick. The defaults already score everything except Strain without an age, and §6 says so. |
| P11 | Existing settings stay. The sheet opens with the Mac's effective values and their sources. Confirming without a change writes the same values and keeps their sources. Apple Health fills only inputs that are still at their default. | The release plan's "Preserve existing explicit settings". The owner sees the sheet once after the update, already filled in. |
| P12 | The app work ships dark behind `GoopFeature.profile`, on in Debug and off in Release until the last step removes it. The Mac routes land first. | AGENTS.md trunk rules: the feature takes several commits. |
| P13 | `score_version` takes a minor bump for the new input and source. An existing config gives the same scores. | `birth_year` is a new engine input; with it unset nothing changes. |
| P14 | **Lead, 2026-12-02: sex is stored. This supersedes P2's "no sex is asked or stored", P5's "never sent or stored" and the rejection below.** The Strain model row becomes one input, `Sex (for baselines)`: Female, Male or Prefer not to say. It is stored on the host as a new config key that the spec rework names. It picks `trimp_profile` and the VO2 max fitness-level bands (feature-pass-2026-12.md §5). Apple Health's `biologicalSex` fills it; `.other` and `.notSet` leave it unset. Prefer not to say keeps the default `trimp_profile` and shows VO2 max without bands. | The owner asked why this was restricted when everything stays on the person's own host. The minimisation rule fit when nothing used sex. VO2 max norms are banded by sex, and a host that already keeps every heart rate and sleep record gains nothing by not keeping it. WHOOP asks "Gender / Physiological Baseline" in its profile (P1's link). Asking sex is also plainer than asking for a "Strain model". The Info.plist string (§8), the draft tests and the `trimp_profile` row change to match when the spec is reworked after the design critique. |
| P15 | **Owner, 2026-12-02: direction B** from [onboarding-critique.md](onboarding-critique.md) (`mockups/screens/onboarding-v2-b.png`). ABOUT YOU holds Sex (for baselines) and Year of birth, with one `FILL FROM APPLE HEALTH` button under them. SCORING holds Max heart rate and Base sleep need, worked out by the host and overridable. | The owner asked for a critique before approving. B asks only what a person knows and puts the computed values underneath, the split WHOOP, Oura, Garmin and Apple use. |
| P16 | **Lead, 2026-12-02: the critique's seven lead calls are accepted as recommended.** (1) The commit label is `SAVE PROFILE`, with the host name only in sentences. (2) Apple Health is offered only while sex or year of birth is unset. (3) The row label stays `SEX (FOR BASELINES)`. (4) While sex is unset or Prefer not to say, the copy says the person is scored as for men, built from `trimp_profile.default` and `population`. (5) A 400 names the refused field in the row's note as well as the caution outline. (6) The `ghoops config set` pointer leaves the first-run sheet. (7) The profile gets its own More section above SCORES, and SCORES keeps STRAIN INTENT, WAKE TARGET, SLEEP SCORE and SCORE VERSION. | onboarding-critique.md, "Questions". The host name follows host-name-spec.md. |
| P17 | **Spec rework, 2026-12-02: the config key is `sex`**, with `"female"`, `"male"`, `"not_stated"` or null, exactly as [vo2max-spec.md](vo2max-spec.md) §3 proposes. `female` and `male` pick the `trimp_profile` option whose `population` matches. `trimp_profile` stays a config key for `ghoops config set` only, and the engine uses it only while `sex` is null or `not_stated`. The phone never writes `trimp_profile`. | One key shared by both specs. The audit's lead decision maps sex to TRIMP and leaves its question 2 (keep or retire `trimp_profile`) open. Keeping the key as the fallback means every existing config scores the same (P11, P13), and a chosen sex always wins, so the phone's one input does what it says. |
| P18 | **Spec rework, 2026-12-02: the source for a value set with `ghoops config set` is `config`**, not P7's `mac`. The four sources are `default`, `config`, `iphone` and `apple_health`. | The host may not be a Mac (host-name-spec.md). Nothing has shipped with `mac`, so the identifier can still change. |
| P19 | **Spec rework, 2026-12-02: `status.profile` also reports `max_hr_estimate`,** the maximum the host would use without the override. | Panel `b-max-hr` shows the estimate beside a measured maximum. Only the host can work it out. |
| P20 | **Spec rework, 2026-12-02: the phone reads the refused field from the 400 message** `Invalid profile field: <field>.`, which the contract fixes word for word. A field it doesn't know marks no row. | P16(5) needs the field. The edit routes already name fields this way, so the error envelope stays unchanged. |
| P21 | **Spec rework, 2026-12-02: copy for states the B panels don't show** is in §4.2 to §4.9: the sex values, the year note when Fitbit's zones or a measured maximum give the maximum, an Apple Health read that fills nothing new, the 400 note per field, the timeout, the sleep-need sub-step and More's summary and unconfirmed caption, and the Health permission text. | Each follows the panel next to it and host-name-spec D10. |
| P22 | **Spec rework, 2026-12-02: one minor `score_version` bump, 3.2.0, covers this spec and vo2max-spec.md.** The first of the two engine steps on `main` sets 3.2.0. The second keeps it, unless a build reporting 3.2.0 was installed in between; then it sets 3.3.0. The lead holds the host install until both engine steps are on `main` (plan, "score_version 3.2.0"). | The audit's lead decision ships TRIMP by sex in the VO2 max bump. `score_version` tells a reader which engine made a score, so it must change between installs, not between commits. |

Rejected:
- **A separate full-screen wizard before Home.** Three rows with defaults fit one sheet, and a wizard would delay the first look at scores.
- **Storing an age.** It goes stale every birthday.
- ~~**Storing biological sex, or asking it.**~~ Superseded by P14 (2026-12-02). The engine needs the model, not the sex. Asking for the model directly, with Apple Health's sex as a suggestion, keeps the stored data to what the engine reads and lets anyone pick either model.
- **The phone estimating maximum heart rate.** That is an engine formula. The row shows `—` until the Mac answers (§4.2).
- **Saving on the phone and syncing later.** A queued profile change would leave the phone's scores and the Mac's disagreeing for hours. Profile changes are rare; the person can try again.
- **A precondition (`if_updated_at`).** Two editors of one person's profile at once is not a real case. The response shows the Mac's truth.

## 1. Facts this design relies on

Line numbers are at `9fb25d7e`; find each site by the code quoted.

- `config.Values` embeds `Score` and adds `Week` (`internal/config/config.go:20-33`). `Score` is echoed in read bodies as `score_config`. `Load` rejects unknown keys (`DisallowUnknownFields`), so a key an older binary doesn't know stops it loading the file.
- Profile-related keys today: `max_hr_override_bpm` 120 to 230 or null, `sleep_base_need_minutes` 360 to 600 (default 450), `trimp_profile` `banister_b192` (default) or `banister_b167` (`config.go` `Defaults` and `Validate`).
- `score.Version` is `3.1.0` (`internal/score/constants.go:21`). vo2max-spec.md §4 plans 3.2.0.
- The engine picks the maximum heart rate in `Engine.rates` (`internal/score/strain.go`): the override, then Google's profile `age` with `round(208 − 0.7 × age)`, then the Fitbit PEAK zone, then a raise from the second-highest workout peak (`"observed"`). Contract §5.4 lists `max_hr_source` as `"override"`, `"age_predicted_profile"`, `"fitbit_zone_peak"` or `"observed"`.
- `banister_b192` comes from men's data and `banister_b167` from women's (scores.md §3.5; Morton 1990). For the same heart-rate reserve, b167 gives 5% to 19% more TRIMP per minute (sex-dependence-audit.md §2.1).
- Google's `user/profile` carries only `age` (data.md row 18). Synthetic fixtures use age 30.
- MORE's `SCORES` section shows `SCORE VERSION`, `MAX HR OVERRIDE`, `SLEEP BASE NEED`, `TRIMP PROFILE` (the raw id), `STRAIN INTENT`, `WAKE TARGET` and `SLEEP SCORE`, then the caption `Change score settings with ghoops config set on your Mac` (`ios/GHealth/Screens/GoopMoreScreen.swift:54-62`). host-name-spec A46 changes that caption to `… on {host}`.
- `ios/GHealth/App/GoopFeature.swift` does not exist yet. The first dark feature to land creates it (this spec or vo2max-spec §6.6).
- The app has no HealthKit code or entitlement today.
- Mutation routes take a JSON body, require the bearer token and never log bodies (contract §7.1). Field errors read `Invalid <area> field: <field>.` (contract, "Edit validation"). The phone refreshes the snapshot after a successful write.
- `ClientError` maps transport failures to `.offline` and `.timedOut` and a 400 to `.rejected` (`ios/GHealthCore/Sources/GHealthCore/API/APIClient.swift`), with "your Mac" sentences that host-name-spec §5.1 replaces.
- host-name-spec gives the phone `HostName` with `.phrase` ("Studio" or "your ghoops host") and `.subject` ("Studio" or "Your ghoops host"), built from `status.server.host_name` (D5, D9). D10: the name goes only in sentences, never in a label in capitals and never with a possessive.

In this spec `{host}` is `HostName.phrase` and `{Host}` is `HostName.subject`. Every example uses the placeholder name `Studio`.

## 2. The inputs

| Input on the phone | Stored on the host as | Sources | Engine use |
| --- | --- | --- | --- |
| Sex (for baselines) | `sex` | default (null); Apple Health; chosen on the phone; `config set` | picks `trimp_profile` (§3.2); the VO2 max factor and levels (vo2max-spec V1a, V6) |
| Year of birth | `birth_year` | default (null, so Google's profile age is used); Apple Health; chosen on the phone; `config set` | the age behind the maximum heart rate (§3.2) and the VO2 max age decade (Conflicts, 2) |
| Max heart rate | `max_hr_override_bpm` | default (null, so the host estimates it); a measured maximum chosen on the phone; `config set` | scores.md §3.3 |
| Base sleep need | `sleep_base_need_minutes` | default; chosen on the phone; `config set` | scores.md §4.4 |

ABOUT YOU on the sheet holds the first two, which a person knows. SCORING holds the last two, which the host works out and the person may override (P15).

## 3. The host

### 3.1 Config

Four new keys in `~/.config/ghealth/config.json`. Each is left out of the file while it is at its default, so a config that never used them stays readable by an older binary. `score_config` and `config show` still print `sex` and `birth_year`, as null when unset.

| Key | In | Type | Default | On load | On write (`config set`, PUT) |
| --- | --- | --- | --- | --- | --- |
| `sex` | `Score` | string or null | null | `"female"`, `"male"`, `"not_stated"` | the same |
| `birth_year` | `Score` | int or null | null | 1900 to 2100 | `year(today) − 100` to `year(today) − 13`, in the reporting zone |
| `profile_sources` | `Values` | object from key to source | `{}` | keys among the four profile keys; values `default`, `config`, `iphone`, `apple_health` | set by the rules below |
| `profile_confirmed_at` | `Values` | Time or null | null | RFC 3339 | set by PUT only |

- The four profile keys are `sex`, `birth_year`, `max_hr_override_bpm` and `sleep_base_need_minutes`. `trimp_profile` is not one of them (P17).
- The load range for `birth_year` is wide on purpose: a year accepted once stays loadable. The write range is the one the phone sees (§3.3).
- A profile key with no entry in `profile_sources` reports `default` when its value equals the default (null for `sex`, `birth_year` and `max_hr_override_bpm`), and `config` otherwise. That covers configs written before this feature.
- `ghoops config set` on a profile key stores the value and the source `config`. `config unset` restores the default and removes the source. `config set <key> null` equals `unset` for the three nullable keys. `config set sex` with any other value exits 2.
- `ghoops config unset profile` removes `profile_sources` and `profile_confirmed_at` together.
- `config show` prints the four keys.
- Config writes from the CLI and from PUT take `<config dir>/config.lock` through `secure.Lock`, so a PUT can't drop a `sport_alias` the CLI wrote at the same moment.
- `score_config` (contract §5.1) gains `sex` and `birth_year`. `profile_sources` and `profile_confirmed_at` are not score inputs and stay out of it.
- `sex` and `birth_year` are never printed in `brief`, logs or CLI messages other than `config show`.

### 3.2 Engine

**TRIMP model.** The effective `trimp_profile` for every score is:
1. `sex` is `female` or `male`: the option whose `population` equals `sex` (`banister_b167` or `banister_b192`).
2. Otherwise: the config's `trimp_profile` (default `banister_b192`).

`score_config.trimp_profile` keeps echoing the config key. The effective id is reported in `status.profile.trimp_profile` (§3.3). `score_constants.strain.trimp` reports the coefficients in use.

**Age.** A new step 2 in the maximum heart rate order:
1. `max_hr_override_bpm` → `"override"`.
2. **New:** `birth_year` → `round(208 − 0.7 × age)` with `age = year(D) − birth_year` → `"age_predicted_birth_year"`. A `birth_year` that gives an age below 1 for D counts as absent for that date.
3. Google's profile age → `"age_predicted_profile"` (unchanged).
4. Fitbit PEAK zone → `"fitbit_zone_peak"` (unchanged).
5. The observed raise applies over 2 to 4, and none of 1 to 4 means `max_hr_unknown` (unchanged).

The phone's `StrainExplain.maxSource` labels the new source `MAX · AGE-BASED`, as it labels Google's age.

**Version.** These two changes take `score_version` to 3.2.0, shared with vo2max-spec.md (P22). A config with `sex` and `birth_year` unset scores exactly as before.

### 3.3 `status.profile`

`status` gains `profile` (contract §5.11). A host built before this feature omits it, and the phone then shows today's MORE rows and no sheet.

Example, `status_full.json` (synthetic, reference date in 2026):

```json
"profile": {
  "confirmed_at": null,
  "sex": {"value": null, "source": "default", "options": ["female", "male", "not_stated"]},
  "trimp_profile": {"value": "banister_b192", "from": "default", "fallback": "banister_b192", "default": "banister_b192",
                    "options": [{"id": "banister_b192", "population": "male"}, {"id": "banister_b167", "population": "female"}]},
  "birth_year": {"value": null, "source": "default", "min": 1926, "max": 2013},
  "fitbit_age": 30,
  "age": {"value": 30, "source": "fitbit_profile"},
  "max_hr_override_bpm": {"value": null, "source": "default", "min": 120, "max": 230},
  "max_hr": {"value": 187, "source": "age_predicted_profile"},
  "max_hr_estimate": {"value": 187, "source": "age_predicted_profile"},
  "sleep_base_need_minutes": {"value": 450, "source": "default", "default": 450, "min": 360, "max": 600}
}
```

| Field | Rule |
| --- | --- |
| `confirmed_at` | Time of the last successful PUT, or null. |
| `sex`, `birth_year`, `max_hr_override_bpm`, `sleep_base_need_minutes` | `value` and `source` are the stored value and its source (§3.1). |
| `sex.options` | The accepted values, in the order the phone lists them. |
| `*.default`, `*.min`, `*.max` | The host's default and the range a write accepts. `birth_year`'s range follows today's date in the reporting zone. |
| `trimp_profile.value` | The effective id (§3.2). |
| `trimp_profile.from` | `"sex"` when step 1 picked it, `"config"` when the config key is set to a non-default id, else `"default"`. |
| `trimp_profile.fallback` | The id used while `sex` is null or `not_stated`: the config's `trimp_profile` (§3.2 step 2). |
| `trimp_profile.default`, `.options` | The default id, and every accepted id in order with the study population its coefficients come from. The phone builds "as for men" or "as for women" from the `population` of `fallback` (§4.2) and holds no copy of either id. |
| `fitbit_age` | Google's profile `age` when `user/profile` is `ok`, else null. It reaches only the paired phone. It is never logged and never in `brief`. data.md row 18 changes to say so. |
| `age` | The age the engine uses for `default_date`: from `birth_year` (`"birth_year"`), else Google's (`"fitbit_profile"`), else `{value: null, source: null}`. |
| `max_hr` | The maximum and source `Engine.rates` picks for `default_date`, even when Strain is null for another reason. `{value: null, source: null}` when it finds none. |
| `max_hr_estimate` | The same pick with the override ignored (steps 2 to 5 of §3.2). Equal to `max_hr` when no override is set. |

### 3.4 `PUT /v2/profile`

Bearer token required, `application/json`, at most 64 KiB, no query string. Unknown keys are ignored. Every key below is required.

```json
{ "sex": "female", "birth_year": 1991, "max_hr_override_bpm": null, "sleep_base_need_minutes": 480,
  "sources": {"sex": "apple_health", "birth_year": "apple_health", "max_hr_override_bpm": "default", "sleep_base_need_minutes": "iphone"} }
```

Validation answers 400 `invalid_request` with the message `Invalid profile field: <field>.`:

| Field | Fails when |
| --- | --- |
| `body` | not a JSON object |
| `sex` | not null and not one of `sex.options` |
| `birth_year` | not null and not an integer in the write range |
| `max_hr_override_bpm` | not null and not an integer from `min` to `max` |
| `sleep_base_need_minutes` | not an integer from `min` to `max` |
| `sources` | missing a key, an unknown source, or a broken rule: `default` needs the default value (null for the three nullable keys); `apple_health` only for `sex` (`female` or `male`) and `birth_year`; `apple_health` and `iphone` need a non-null value; `config` only when the stored source is already `config` and the value is unchanged |

The body never carries `trimp_profile` (P17).

On success, under `config.lock`: load the config, replace the four values and their sources, set `profile_confirmed_at` to now, validate, save atomically and answer 200 with the envelope, `kind: "profile"` and `profile` (§3.3) rebuilt from the saved config. Other keys (`trimp_profile`, `sport_aliases`, `strain_intent`, `wake_target`, `week_targets`, `host_name`) are untouched. The same body sent twice gives the same values with a later `confirmed_at`. Scores change on the next request, because the server reloads config per request.

405 sets `Allow: PUT`. `/v2/profile/` is `not_found`. Logs carry method, path, status and duration only, as for every route.

### 3.5 Rollback

A config holding `sex`, `birth_year`, `profile_sources` or `profile_confirmed_at` fails to load in an older binary. Before installing an older binary, run `ghoops config unset sex`, `ghoops config unset birth_year` and `ghoops config unset profile`. install.md gains these lines. vo2max-spec has the same need for `sex`; one line covers both.

## 4. The phone

Mockup panels: [mockups/onboarding-v2.html](mockups/onboarding-v2.html), direction B, rendered in `screenshots/onboarding-v2/b-*.png`. The sex sub-step is `a-sex.png`, which B shares. The sleep-need sub-step has no v2 panel; it follows `mockups/screens/onboarding-sleep-need.png` with §4.4's copy.

### 4.1 When the sheet opens

By itself, once, when all of these hold:
- `GoopFeature.profile` is on;
- the latest snapshot has `status.profile`, and its `confirmed_at` is null;
- this pairing has no "offered" mark (an app-group default keyed by the paired URL);
- Home is on screen and no live session cover is open.

Opening it sets the mark. Saving makes `confirmed_at` non-null, so it never opens by itself again. Closing it with × writes nothing (P10). MORE's `PROFILE` row opens it at any time (§4.6).

### 4.2 The PROFILE sheet (`b-first-run`, `b-health`, `b-no-data`, `b-error`, `b-reopen`)

A `GoopTaskSheet` titled `PROFILE`, × on the right. Top to bottom:

1. **NOT SAVED banner**, only after a failed save (§4.5).
2. **Lead sentence** in `bodyMid` `legendText`: `Two things about you. {Host} works out the rest.`
3. **`ABOUT YOU`** (`GoopSectionLabel`), two `GoopRow`s with a note (§4.8) and a `chevron.right`:

   | Row | Value | Note |
   | --- | --- | --- |
   | `SEX (FOR BASELINES)` | `Not set`, `Female`, `Male` or `Prefer not to say`, in `rowValue` | see below |
   | `YEAR OF BIRTH` | the year in Sofia (`valueRow`), or `Not set` in `rowValue` | see below |

   **Sex note:**
   - null: `Until you choose, Strain is scored as for {people}` (`b-first-run`, `b-no-data`).
   - `not_stated`: `Strain is scored as for {people}`.
   - `female` or `male`: the source words (§4.7), for example `From Apple Health` (`b-health`).

   `{people}` is `men` when the `population` of `trimp_profile.fallback` is `male`, and `women` when it is `female`. That is the model a null or `not_stated` sex scores with, whatever the stored sex is. With the default config it reads "as for men", as P16(4) says. The phone holds no id.

   **Year note:**
   - set: the source words, for example `From Apple Health` (`b-health`).
   - unset, `fitbit_age` not null: `Using age {fitbit_age} from your Fitbit profile` (`b-first-run`).
   - unset, no `fitbit_age`, `max_hr_estimate.value` null: `Needed to score Strain` (`b-no-data`).
   - unset, no `fitbit_age`, an estimate from Fitbit's zones or workouts: `Optional while Fitbit's heart-rate zones give your maximum`.

4. **Apple Health** under the two rows (P16(2)):
   - **Button.** A full-width `GoopButton(.outline)`, `FILL FROM APPLE HEALTH` (`b-first-run`). Shown only when `HKHealthStore.isHealthDataAvailable()` is true, the draft's sex or year is unset, and the sheet hasn't read Apple Health since it opened. Tapping it runs §4.9's read.
   - **After a read,** a `GoopFootnote` replaces the button:
     - it filled one or both rows: `Filled in from Apple Health. ghoops only read them.` (`b-health`)
     - it found nothing (or access was denied, P6): `Apple Health shared nothing. Choose them above.` (`b-no-data`)
     - it found values, but only for rows already set: `Apple Health had nothing new. Choose them above.`
   - A reopened sheet with sex and year set shows neither (`b-reopen`).
5. **`SCORING`** (`GoopSectionLabel`), two `GoopRow`s with a note and a `chevron.right`:

   | Row | Value | Note |
   | --- | --- | --- |
   | `MAX HEART RATE` | `max_hr.value` in Sofia with `bpm` in `unit`; `—` when null or unknown (below) | see below |
   | `BASE SLEEP NEED` | the draft's value as `h:mm` in Sofia | source words (§4.7), for example `Default`, `Chosen on this iPhone` |

   **Max heart rate value and note,** first match wins:
   1. The draft holds a measured maximum: its number; `Your measured maximum`.
   2. The draft's year differs from the stored one (Apple Health, a chosen year, or a switch back to Fitbit's age): `—`; `{Host} works this out when you save` (`b-health`, `b-error`). The phone never estimates a maximum.
   3. From `max_hr.source`: `override` → `Your measured maximum`; `age_predicted_birth_year` or `age_predicted_profile` → `Estimated from age {age.value}` (`b-first-run`, `b-reopen`); `fitbit_zone_peak` → `From Fitbit's heart-rate zones`; `observed` → `Raised by a workout`.
   4. `max_hr.value` null: `—`; `Not known until you add your year of birth` (`b-no-data`).

   The age in a note is always the host's `age.value`; the phone never subtracts years itself.
6. **Footnotes** (`GoopFootnote`), in this order: `Most people leave these as they are.` and `{Host} keeps your profile. Change it any time in More.` The sheet carries no `ghoops config set` pointer (P16(6)).
7. **Commit** `SAVE PROFILE` with `checkmark` (P16(1)), always enabled. While the PUT runs, the commit shows its busy state and the rows don't respond. On 200 the sheet closes and the app refreshes the snapshot.

### 4.3 VoiceOver and large text

- Each row is one element: the label in sentence case, the value, the note, and the button trait. `—` reads "Not known".
- At accessibility sizes the row's value moves under its label (DESIGN.md Layout), and the outline button grows with its text.
- When the NOT SAVED banner appears, VoiceOver focus moves to it.

### 4.4 Sub-steps

Each is a sub-step of the same sheet: `chevron.left` on the left, × on the right, `GoopChoiceRow` rows with a leading symbol and a trailing note, a `GoopFootnote`, and a `USE` commit with `checkmark`. A row that needs a number opens a system wheel `Picker` under it, tinted `strain`, bounded by the host's `min` and `max`. USE copies the choice into the draft and returns to the main sheet; nothing is sent until SAVE PROFILE.

**`SEX`** (`a-sex`). Rows `FEMALE` (`person`), `MALE` (`person`) and `PREFER NOT TO SAY` (`hand.raised`), one per entry of `sex.options`, in that order. The trailing note on the row Apple Health reported is `Apple Health`. USE is disabled until a row is chosen. Footnote: `{Host} uses this only to pick baselines, such as the formula behind Strain. Prefer not to say scores Strain as for {people}.` vo2max-spec's build adds a sentence about VO2 max levels when its view ships (Conflicts, 4).

**`YEAR OF BIRTH`** (`b-year`):
- `APPLE HEALTH` (`heart.text.clipboard`), note the year. Shown only after a read found a year.
- `FITBIT PROFILE` (`person.crop.circle`), note `Age {fitbit_age}`. Shown only when `fitbit_age` is not null. Sends `birth_year: null` with source `default`.
- `CHOOSE A YEAR` (`calendar`), note the chosen year or `Choose`. Its wheel lists the host's range, newest first, and starts at the stored year, else the Apple Health year, else the middle of the range.

Footnote: `{Host} keeps only the year, so your age never goes stale.`

**`MAX HEART RATE`** (`b-max-hr`):
- `ESTIMATE FROM AGE` (`heart`), note `max_hr_estimate.value` with `bpm`, or `—` when it is null or the draft's year changed. Sends `max_hr_override_bpm: null` with source `default`.
- `MEASURED MAXIMUM` (`waveform.path.ecg`), note the chosen value with `bpm` or `Choose`. Its wheel lists the host's range in `bpm` and starts at the stored override, else `max_hr.value`, else the middle of the range.

Footnote: `{Host} estimates your maximum from your year of birth and raises it when a workout goes higher. Use a measured maximum only if a test gave you one.`

**`BASE SLEEP NEED`** (no v2 panel; layout as `onboarding-sleep-need.png`):
- `DEFAULT` (`moon`), note the host's default as `h:mm`. Sends the default with source `default`.
- `YOUR OWN` (`slider.horizontal.3`), note the chosen value or `Choose`. The wheel lists the host's range in 5-minute steps, plus the stored value when it is off that grid.

Footnote: `Each night's need starts here. {Host} adds time after a hard day or short nights, and takes off naps.`

### 4.5 Errors (P16(5), `b-error`)

On any failed save the draft stays, the sheet stays open, and a caution `GoopBanner` titled `NOT SAVED` appears at the top. Its sentence comes from `ProfileText.saveFailure(_:host:)` in GHealthCore:

| Failure | Banner sentence |
| --- | --- |
| `.offline` | `ghoops couldn't reach {host}, so your profile isn't saved. Your choices are kept; save again when {host} is back.` |
| `.timedOut` | `{Host} is taking too long, so your profile isn't saved. Your choices are kept.` |
| 400 (`.rejected`) | `{Host} didn't accept your profile. Your choices are kept; check the marked row and save again.` |
| `.unauthorized`, `.profileMismatch`, `.rateLimited`, `.storeUnavailable`, `.incompatibleVersion` | the existing `ClientError` sentence with the host name (host-name-spec §5.1) |
| anything else | `{Host} couldn't save your profile. Your choices are kept; try again.` |

**A 400 names its field** (P20). `put(profile:)` reads the error body's `message`. When it is exactly `Invalid profile field: <field>.` and the field is one of the four keys, that row gets a 1 pt `caution` outline, and its note is replaced, in `caution`, by:

| Field | Note |
| --- | --- |
| `sex` | `{Host} didn't accept this choice. Choose again.` |
| `birth_year` | `{Host} didn't accept this year. Choose again.` |
| `max_hr_override_bpm` | `{Host} didn't accept this maximum. Choose again.` |
| `sleep_base_need_minutes` | `{Host} didn't accept this sleep need. Choose again.` |

`body`, `sources` and any other field mark no row. After a 400 the phone refreshes the snapshot so the wheels pick up new limits. The mark clears when the person changes that row or saves again.

### 4.6 MORE (P16(7), `b-more`)

With `GoopFeature.profile` on and `status.profile` present:
- A new section `YOU` sits between `DATA COLLECTION` and `SCORES`. It holds one `GoopRow` `PROFILE` with `chevron.right` that opens the sheet, and a note summarising the profile, parts joined by ` · `:
  - sex: `Female`, `Male`, `Sex not given` (`not_stated`) or `Sex not set` (null);
  - age: `born {birth_year}`, else `age {fitbit_age}`, else left out;
  - `max {max_hr.value} bpm`, or `max —`;
  - `sleep need {h:mm}`.

  Example: `Female · born 1991 · max 184 bpm · sleep need 8:00`.
- While `confirmed_at` is null, a caption under the row: `Not confirmed yet. {Host} is using these.`
- `SCORES` keeps `SCORE VERSION`, `STRAIN INTENT`, `WAKE TARGET`, `SLEEP SCORE` and the caption `Change score settings with ghoops config set on {host}`. `MAX HR OVERRIDE`, `SLEEP BASE NEED` and `TRIMP PROFILE` leave it.

With an older host (no `status.profile`) or the flag off, MORE stays as it is today.

### 4.7 Source words

| Source | Note |
| --- | --- |
| `default` | `Default` |
| `config` | `Set on {host}` |
| `iphone` | `Chosen on this iPhone` |
| `apple_health` | `From Apple Health` |

The sex and year notes for unset values, and every max heart rate note, are in §4.2. No note names a machine with a possessive (host-name D10).

### 4.8 Components

- `GoopRow` gains an optional `note:`, set in `rowNote` `text2` under the label, as `GoopSheetRow` draws its note. The row grows to fit; the 48 pt minimum stays. With `noteTone: .caution` the note is `caution` and the row gets the 1 pt `caution` outline (§4.5).
- The wheel is a system `Picker(.wheel)`, the first in the app. DESIGN.md records it (§8).
- `FILL FROM APPLE HEALTH` is an existing `GoopButton(.outline)`. No new component.

### 4.9 Apple Health (P5 is superseded by P14)

- **What is read.** Two characteristics, only when the person taps `FILL FROM APPLE HEALTH`: date of birth and biological sex. `requestAuthorization(toShare: [], read: [dateOfBirth, biologicalSex])`, then `dateOfBirthComponents()` and `biologicalSex()`. iOS shows its permission sheet the first time.
- **What is kept.** Only the year of the date of birth, and `.female` or `.male` mapped to `female` or `male`. `.other`, `.notSet`, a thrown error or a missing year mean "not found" for that input. Denied access looks the same as no data (P6).
- **Where it goes.** Into the open draft only. The phone stores neither value: not in the app group, not in the cache, not in a log. They reach the host only when the person taps SAVE PROFILE, with the source `apple_health`, and the host keeps them as `sex` and `birth_year` (P14). Closing the sheet drops them.
- **What is filled.** Only rows whose draft value is unset (P11). A value Apple Health found for a row already set appears in that row's sub-step (the `Apple Health` note on a sex row, the `APPLE HEALTH` year row), where the person can choose it.
- **What is written.** Nothing. There is no `NSHealthUpdateUsageDescription`.
- **Capability.** The app target gains `com.apple.developer.healthkit`, with `com.apple.developer.healthkit.access` empty (no clinical records, no background delivery). The widget extension doesn't.
- **Info.plist** `NSHealthShareUsageDescription`: `ghoops reads your date of birth and sex once, to fill in your profile. Only your year of birth and sex are sent to your ghoops host, which keeps them.` It is fixed text, written before any host name is known, so it uses the fallback phrase (host-name D11).
- **Testing.** A `HealthProfileReader` protocol in GHealthCore, with the HealthKit implementation in the app target and a fixture implementation chosen by `-GHealthAppleHealth female|male|other|empty|unavailable`. The fixture's year of birth is a synthetic constant, 1991.

## 5. Contract and document changes

- contract.md §5.1: `kind` gains `profile`; `score_config` gains `sex` and `birth_year`; `trimp_profile` applies only while `sex` is null or `not_stated`.
- contract.md §5.4 and §5.15: `max_hr_source` gains `"age_predicted_birth_year"`.
- contract.md §5.11: `status.profile` (§3.3), with the older-host rule.
- contract.md §5.14: `config` values gain the four keys; `config unset profile`.
- contract.md §7.1 and §7.2: `PUT /v2/profile`, with `Invalid profile field: <field>.`
- scores.md §0.1: `sex`, `birth_year` and the TRIMP rule; §3.3: the new order; §3.5: the TRIMP pick.
- data.md row 18: `age` reaches the paired phone in `status.profile`, never logs or `brief`. A new row: `sex` and `birth_year` are kept in `config.json` (mode 0600), sent only to the paired phone, never in `brief` or logs.
- install.md: the rollback lines (§3.5).
- README "Set your profile": the phone's PROFILE sheet first, the `config set` lines as the alternative on the host.

## 6. What a skipped input does

| Input | Without an answer | Effect on scores |
| --- | --- | --- |
| Sex | null: the config's `trimp_profile`, default `banister_b192` (men's model). VO2 max shows no levels. | Strain uses the men's coefficients unless `trimp_profile` was set otherwise. The sheet says so in the row note. |
| Year of birth | Google's profile age, then Fitbit's PEAK zone, then workout peaks | With none, Strain, zone minutes and workout Strain show `—` with `max_hr_unknown`, and live sessions show `ZONE —`. Recovery and Sleep are unaffected. The rows say `Needed to score Strain` and `Not known until you add your year of birth`. |
| Max heart rate | the host's estimate | none beyond the estimate's own error |
| Base sleep need | the host's default | Sleep Performance, the nightly need and the Sleep share of Recovery use the default base. |

## 7. Tests

All use synthetic fixtures and stub servers. The release plan asks for two profiles, a denied Health permission, no age and no usable maximum, and a restart.

**Go**
- Config: the `sex` values, `birth_year` write and load ranges; a config without the new keys loads and saves without them; source inference for old configs (`default` and `config`); `config set` records `config` and `unset` removes it; `config unset profile`; concurrent `config set sport_alias.X` and PUT both survive (`config.lock`).
- TRIMP pick, on `store_full` at 2026-03-10: `sex` null → `banister_b192`; `female` → `banister_b167`; `male` with `trimp_profile` `banister_b167` → `banister_b192`; `not_stated` with `trimp_profile` `banister_b167` → `banister_b167`. Each Strain matches `ComputeMinutes` with the coefficients in `score_constants.strain.trimp`. With `sex` and `birth_year` unset, every existing golden is unchanged apart from `score_version` and the new null fields.
- Maximum: `birth_year` gives `age_predicted_birth_year` with the age of D's year; override beats `birth_year`, which beats Google's age; an age below 1 counts as absent; a store with no profile age, no PEAK zone and no override gives `max_hr` and `max_hr_estimate` null and Strain `max_hr_unknown`; with an override, `max_hr_estimate` still reports the age estimate.
- `status.profile` in the `status_full.json` and `status_new_user.json` goldens; `trimp_profile.from` for each of its three values; `brief` and logs never contain `fitbit_age`, `sex` or `birth_year`.
- `PUT /v2/profile`: success returns the rebuilt profile and keeps other keys, including `trimp_profile`; each row of the §3.4 table fails with its field and the exact message; the same body twice; 405 and the trailing slash.
- Restart: after a PUT, a new `serve` process on the same state directory reports the same `status.profile`.

**GHealthCore**
- `Profile` decodes from both status goldens and the `profile` response fixture, and is nil for a status without it.
- `ProfileDraft`: built from the profile; echoes the stored source for an untouched key; a default choice sends the default with `default`; Apple Health fills only unset inputs; `.other` and an empty read fill nothing; the request body matches §3.4 field for field and never holds `trimp_profile`.
- `ProfileText`: every note of §4.2 and §4.7 from fixture profiles, with `HostName` known and unknown; `{people}` from `population`; the summary of §4.6; `saveFailure` for each row of §4.5; the 400 field parse, including an unknown field and a changed sentence.
- No profile string contains `Mac` (host-name lint `macword`).

**UI** (fixture sets `profile_new`, `profile_no_max` and `profile_set`, and `-GHealthAppleHealth`)
- `testProfileFirstRun`: the sheet opens over Home (`b-first-run`); FILL with `female` fills both rows (`b-health`); the max row shows `—` with its note; SAVE PROFILE sends the expected body to the fixture API; the sheet closes; MORE's PROFILE row shows the summary.
- `testProfileDeclined`: FILL with `empty` shows `Apple Health shared nothing.` (`b-no-data`); × writes nothing; a relaunch doesn't reopen the sheet; MORE shows `Not confirmed yet.`
- `testProfileNoMaximum`: `profile_no_max` shows `Needed to score Strain` and `Not known until you add your year of birth`; choosing a year and saving clears both.
- `testProfileSubSteps`: SEX (`a-sex`), YEAR OF BIRTH (`b-year`) and MAX HEART RATE (`b-max-hr`) show their rows, notes and footnotes; a measured maximum shows on the main row at once.
- `testProfileSaveFails`: the fixture API is unreachable; the NOT SAVED banner shows (`b-error`) and the draft stays. A second case answers 400 for `birth_year`; the year row shows its caution note.
- `testProfileReopen`: `profile_set` shows no Apple Health button (`b-reopen`).
- `testProfileOlderHost`: a snapshot without `status.profile` shows no sheet and today's MORE rows.

## 8. DESIGN.md and AGENTS.md

DESIGN.md, after The Host's-Limits Rule (The Mac's-Limits Rule until host-name HN4 renames it):

> **The Profile Rule.** The phone edits the host's profile in one place, the PROFILE sheet, and keeps no copy. Every value it shows, every default it offers and every range its wheels allow come from `status.profile`. Each row names where its value came from in its note. A value only the host can work out shows `—` until the host answers. Facts a person knows about themselves come first; values the host works out come underneath, with an override.

DESIGN.md, Form rows and pickers, a new bullet:

> **Number input:** a system wheel `Picker`, tinted `strain`, under the selected `GoopChoiceRow` of a sub-step, bounded by the host's range. Used for year of birth, maximum heart rate and sleep need.

DESIGN.md, Don't: change "Don't add settings switches on the phone. Settings live on the Mac (`ghoops config set`)." to "Don't add settings switches on the phone. Settings live on the host (`ghoops config set`); the PROFILE sheet edits the host's profile and stores nothing on the phone." If HN4 has already reworded the line, keep its wording and add the clause after the semicolon.

AGENTS.md hard rules, after the edit-limits rule: "The profile sheet reads every value, default and range from `status.profile` and keeps no copy ([onboarding-spec.md](onboarding-spec.md))."

## 9. Decisions

Owner: none open. The owner chose direction B (P15) and kept Apple Health reading (onboarding-critique.md, "Inputs since the spec").

Lead, from the first review (2026-11-22), still in force: ages 13 to 100 for `birth_year`; Google's profile age sent to the paired phone; the owner's install shows the sheet once after the update, filled in with today's values; `birth_year` in plain `config.json`, now with `sex` beside it. The fourth call, `MALE MODEL` and `FEMALE MODEL`, is superseded by P14.

Lead, for this rework: P17 to P22, and the conflicts below.

## Conflicts for the lead

These are in [vo2max-spec.md](vo2max-spec.md) and the host-name rules (DESIGN.md). Neither file is edited here.

1. **`sex` changes scores, so it changes `score_version`.** vo2max-spec §3 says `sex` "changes no score other than the VO2 max level and doesn't change `score_version` by itself". Under P14 and the audit's lead decision it also picks the TRIMP model (§3.2). Both specs land under one 3.2.0 (P22), so the version is right either way, but vo2max-spec §3's sentence should say so.
2. **Which age the VO2 max level uses.** vo2max-spec §8 ("Level") takes the age "from `user/profile` (as §3.3 does)", and `age_unknown` means "profile not `ok` or no age". After this spec, scores.md §3.3 uses `birth_year` first. The level should use the engine's age for D (`status.profile.age`): `birth_year`, else Google's. Otherwise a person who sets only a year of birth gets `age_unknown`, and the max heart rate and the level use different ages.
3. **Which spec adds `sex`.** vo2max-spec §3 and §9 step 1 say whichever build lands first adds the key. This spec adds `profile_sources.sex` and the TRIMP rule too. If the VO2 max engine step lands first, it adds the bare key, and plan step O1 adds the sources and the CLI source rule on top. Nothing else conflicts.
4. **The sex footnote.** onboarding-critique finding 4 says the VO2 max build adds "and shows VO2 max without fitness levels" to the SEX sub-step footnote. vo2max-spec doesn't list it. It should go into vo2max-spec §9 step 3, so that the sentence only appears once the view ships.
5. **The VO2 max nudge copy** (vo2max-spec §6.2, §6.3) says `Set it in More, Profile.` With direction B the path is More › YOU › PROFILE. `More, Profile` still reads correctly; no change needed unless the lead wants the section named.
6. **Host-name dependency.** host-name-spec's inventory (§1) predates this sheet and has no rows for it. Every sentence here uses `HostName` (§1 of this spec), so the iOS steps need host-name HN2 on `main` first. Profile strings fall under HN4's `macword` lint.
7. **DESIGN.md rule name.** §8 anchors the Profile Rule after The Host's-Limits Rule, which HN4 renames. Whichever lands second uses the name on `main`.
8. **`GoopFeature.swift`.** vo2max-spec §6.6 and this spec both add a flag to a file that doesn't exist yet. The first to land creates it.


## Lead review, 2026-12-02

- **P17 to P22 are accepted.** P22: the lead holds the host install until both 3.2.0 engine steps (onboarding O2 and VO2 max) are on `main`.
- **Conflicts 1, 2 and 4** are fixed in vo2max-spec §10.2.
- **Conflicts 3, 7 and 8:** whichever lands first does the shared work, and the second builds on it.
- **Conflicts 5 and 6:** nothing needed.
- **Sol's O1 questions (2026-12-02):**
  1. **No CLI privacy split.** Everything runs on the person's own host, and the CLI already prints health data. `config show`, `status` and the HTTP bodies all share one report builder and show the same profile fields.
  2. **`PUT /v2/profile` accepts an unchanged `birth_year` and source** even after that year falls outside the rolling write range. This follows P11's promise to preserve existing settings. A changed year must still be within range.
