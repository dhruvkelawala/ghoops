# ghoops: widgets redesign, Ridge (build spec)

Status: build-ready, written 2026-12-02 by the design delegate against `main` at `b807292d`. It changes no code. The owner picked direction 2 · Ridge on 2026-12-02, and the lead answered the open questions the same day (§17). The build plan is [widgets-redesign-plan.md](widgets-redesign-plan.md). The research is [widgets-redesign-research.md](widgets-redesign-research.md). The decision is [feature-pass-2026-12.md](feature-pass-2026-12.md) §8.

Pictures:
- `mockups/screens/widgets-redesign-2.png` is the full Ridge board: every surface in every state, re-rendered on 2026-12-02 with labels beside their values.
- `mockups/screens/widgets-ridge-medium.png` is a 700-px crop. It shows the small, medium and large widgets fresh, then the medium stale and with no data.
- Both are drawn by the app's own SwiftUI parts: `ScoreText`, the `Goop` type scale with the bundled fonts, the colour tokens and `NightRidgeArt` drawing the preview fixture's night. They were rendered in a throwaway package outside the repo. Values are synthetic, from `fixtures/v2/preview/snapshot_fresh.json` (Tue 10 Mar 2026). The ended note uses the host-name placeholder `Studio`.
- They were checked side by side against `screenshots/background-cards/home-ridge.png`. The art, glow, moon, numerals, labels, score colours and rim match Home.

Where this spec and the pictures disagree, this spec wins.

## 0. In plain words

Last night's Night ridge becomes the picture on every Home Screen widget, so a widget is a small window onto Home. The scores sit on it as big numbers, each with its name beside it in small capitals (`93% SLEEP`), and a thin bar in the score's colour underneath. When the data is old or missing, the night turns grey, as Home does.

On the Lock Screen, the rectangle draws last night's skyline as a silhouette. During a workout, the last 16 minutes of heart rate draw their own ridge in the Live Activity, coloured by zone.

Nothing new comes from the host. One new list of recent heart-rate readings goes from the app to its own Live Activity.

## 1. Decisions

| # | Decision | Source |
| --- | --- | --- |
| D1 | Direction 2 · Ridge for every surface. | Owner, 2026-12-02 |
| D2 | **Labels sit beside their values**: the value first, then its label in small capitals on the value's baseline, to the right (`93% SLEEP`, `22:19 BED BY`, `56 ms HRV`). A label never sits above its value. | Owner, 2026-12-02: "on top it looks very weird" |
| D3 | Where a label can't fit beside its value, it goes **under** the value, never above. That happens in two places, measured in §4.4 and §6.1: the Live Activity's three-stat row and the Strain circular Lock Screen widget. | This spec, from D2's "unless it truly can't fit" |
| D4 | A large Home Screen widget is added as a new family of `ScoresWidget`. | Lead |
| D5 | Widgets always draw Night ridge, whatever background the owner picks in More. | Lead |
| D6 | The app sends the recent heart rate to the Live Activity (§7). | Lead |
| D7 | The small widget defaults to Recovery, with "Sleep, Recovery, Strain" as a choice in its settings. The existing choices Strain, Sleep and HRV stay, so widgets already on the owner's Home Screen keep their setting. | Lead; this spec for keeping the existing choices |
| D8 | The art is a removable container background, so StandBy and the tinted and clear Home Screens show the numbers alone. | This spec, Apple's Widgets HIG |
| D9 | The Live Activity's height stays at or under 160 pt. The Ridge layout measures 154 pt in every state. | DESIGN.md "Live Activity with a target" |

## 2. Rules every surface keeps

- **Values come only from the host.** Each widget reads the cached snapshot through `ScoresProvider.load`, as today. The phone computes no score, band, zone edge or target.
- **No engine numbers.** Meters use the schema ranges: 0 to 100 % for Sleep and Recovery, 0 to 21 for Strain (`GoopScore.maximum`). The Strain target comes from the Live Activity's `targetLow` and `targetHigh`. Zone colours come from `LiveReadout` and the per-reading zones the app computes with the host's `score_constants` (§7). The heart-rate trail scales to its own lowest and highest reading, which is a drawing rule, not an engine number. The goop lint's `enginenumber` rule must pass unchanged.
- **Honest display** (DESIGN.md The Missing-Is-Grey Rule):
  - A missing value is `—` in `text2` with an empty meter track, never 0.
  - Stale values draw at `Goop.Opacity.stale` with the amber clock and `WidgetFreshness.badge`: the data's age (`7h`), or the scores' day (`Tue 10`) after a possible wake.
  - Stale and empty widgets draw the art's no-data look (`Goop.RidgePalette.missing`) and drop the rim and sheen, as Home's no-data cards do (The Cards-Take-The-Art Rule).
  - A fresh snapshot whose sleep has no stages (`NightRidgeNight(sleep:)` returns nil, for example a classic sleep) also draws the grey ridge, exactly as Home does. The scores stay at full strength because they are fresh.
- **The live states keep their meaning** (DESIGN.md Live heart rate): `ZONE 4` in the zone's colour, `ZONE —`, `NO HR` only when no heart rate has arrived, `RECONNECTING` in `caution` with the last reading at 55 %, and `ENDED` for the 15-minute summary.
- **The Host-Name Rule** (DESIGN.md). No widget or Live Activity copy says "Mac". The ended note reads `ActivityContentState.endedNote`, which host-name C13 and C14 turn into "Saved on your phone. Final Strain comes from Studio." The widget gallery description becomes `Recovery, strain and sleep from ghoops` (host-name W1). Whichever build lands second keeps both changes.
- **The Two Voices Rule.** Numbers, including the clock times shown as values (`23:12 – 06:29`, `22:19`), are Sofia. Labels are uppercase Nunito. Captions with a number inside words (`6:55 asleep`, `Bed by 22:19`) stay Nunito.
- **The Enum-Only Rule.** Every text takes its font through `.goop(.style)`. The new styles are listed in §3.4.
- **Dynamic Type.** Widgets force `.dynamicTypeSize(.large)`, as today.

## 3. Shared parts

### 3.1 The art moves to shared code

- **Move to GHealthCore** (`Sources/GHealthCore/Presentation/NightRidgeNight.swift`): `NightRidgeNight` and its `init?(sleep:)`. It is pure data, so Core tests can cover it.
- **Move to `ios/Shared/Goop/`**: `NightRidgeArt.swift` and `GoopBackgroundSeed` (today at the end of `GoopBackgroundArt.swift`). `Goop.RidgePalette` is already in `ios/Shared/Goop/GoopTokens.swift`. `NightRidgeArt` needs nothing else from the app target.
- **The seed** moves to the App Group, so the widget's stars and ridges match Home's. `GoopBackgroundSeed.phone` reads and writes `goop.background.seed` in `UserDefaults(suiteName: SharedAppGroup.id)`. On first read it copies an existing value from `UserDefaults.standard`, so Home's picture doesn't change. The widget reads the same key and never writes it. Without a value it draws with seed 0 until the app next runs.
- **The date** passed to `NightRidgeArt` is the snapshot's `default_date`, as Home passes it.
- Home must look identical after the move (plan R1 checks it pixel for pixel).

### 3.2 Drawing a slice at widget size

The art is designed on a 402 × 874-pt canvas (`moon` at `0.815 × width`, ridges against fixed heights). A widget shows one slice of that canvas, drawn straight into a bitmap at the widget's pixel size. The full canvas is never drawn.

| Family | Slice of the 402 × 874 canvas (x, y, width) | Height follows the widget's aspect |
| --- | --- | --- |
| Small | 170, 40, 232 | 232 |
| Medium | 0, 28, 402 | 188 |
| Large | 0, 0, 402 | 421 |

- `RidgeSlice.render(night:date:seed:slice:size:scale:) -> CGImage?` in `ios/Shared/Goop/` makes a `CGContext` of `size × scale` pixels. It scales by `size.width / slice.width × scale`, translates by `−slice.origin`, flips, and calls `NightRidgeArt.draw(in:size: 402 × 874)`.
- The provider renders the slice once per timeline in `ScoresProvider`, for `context.displaySize` at the screen scale, and passes it in the entry. Views never draw art.
- No blur. The widget shows the sharp art under a veil (§3.3), like Home's background, not a card's blurred slice.
- Cost: the large slice at 3× is about 1.1 million pixels (4.3 MB). The provider logs render time with the same `Logger` category Home uses ("HomeArtwork"). Apple publishes no memory limit for widget extensions, so plan R3 measures and records peak memory and render time on the Simulator, and the owner's device check repeats it.

### 3.3 The widget shell

Every Home Screen widget is built the same way:

1. **Container background** (`.containerBackground(for: .widget)`): the slice image, then a veil, a linear gradient of `ridgeLayer4` from 0 % to the family's end opacity:

   | Family | Veil starts (fraction of height) | End opacity |
   | --- | --- | --- |
   | Small, one value | 0.40 | 0.82 |
   | Small, all three | 0.00 | 0.86 |
   | Medium | 0.35 | 0.85 |
   | Large | 0 % at 0.30, 72 % at 0.56, 90 % at 0.80 | |

   The veil keeps the brightest text background under the bar of numbers dark enough to read; it is the same idea as Home's card veil.
2. **Sheen and rim** (fresh only): the 5 % white top sheen (`Goop.CardGlass` sheen) and the 1-pt rim light in `ridgeRim` (34 % at the top, 10 % at 30 %, 4 % at the bottom), drawn inside the widget's own corner. Stale, empty and unpaired widgets drop both.
3. **Content** on top, with `.contentMarginsDisabled()` as today and the padding of each family below.

Parts in `ios/Shared/WidgetViews/Ridge/`:
- `RidgeLabelled(label:style:) { value }`: an `HStack(alignment: .firstTextBaseline, spacing: 5)` holding the value, then the label in `labelWidgetSmall`, `textSoft`, one line, fixed size. It implements D2.
- `RidgeMeter(fraction:color:)`: 3 pt high, `radiusMark` corners, track white at 16 %, fill clamped to 0…1. With no value it draws the track alone.
- `RidgeStaleBadge(text:)`: the clock in `caution`, then the text in `text2`, both `captionWidget`. It replaces the medium header's sync time and sits top right elsewhere.
- `RidgeWeekBars`: seven bars, 11 pt wide with 5-pt gaps and 30 pt high, filled with `GoopScore.sleep`'s colour. A missing night leaves a gap. Each bar has its weekday initial under it in `captionWidget`, today's in `text1` and the rest in `text2`.

### 3.4 New type styles

Add these to `Goop.TextStyle` (Sofia 750, fixed, cap 1, the way widget styles are today) and show them in the component gallery:

| Style | Size | Use |
| --- | --- | --- |
| `scoreWidgetHero` | 42 | The small widget's one value (through `ScoreText(size:)`; HRV through the style) |
| `scoreWidgetRow` | 28 | The medium and large score row |
| `scoreWidgetList` | 22 | The small "all three" rows |
| `valueWidgetSide` | 20 | The large widget's BED BY and HRV |
| `valueLockHero` | 22 | Circular Lock Screen values |
| `valueLockTime` | 12 | Bedtime and wake in the rectangular Lock Screen widget |
| `valueIslandHR` | 30 | The bpm in the expanded Dynamic Island |

Existing styles used: `valueSmall` 14 (last night's times), `labelWidgetSmall` 10, `labelMicro` 10, `labelLock` 8, `labelLockRow` 11, `captionWidget` 10, `unitSmall` 10, `bodyMid`, `valueLock` 16, `valueIsland` 18, `valueLiveStat` 22, `valueLiveActivityHR` 40, `labelTiny` 11, `legend`, `bodySmall`.

`ScoreText` keeps drawing `%` at 62 % of the value size.

## 4. Home Screen

Sizes are for the 393-pt iPhone class (`systemSmall` 158 × 158, `systemMedium` 338 × 158, `systemLarge` 338 × 354). Layouts use stacks and spacers, not fixed positions, so other iPhone sizes scale.

### 4.1 Small (158 × 158), one value

Padding 14 on every side. The art's moon and the right half of the skyline fill the top.

- **Top right:** the stale badge, 13 from the top and 12 from the right, when stale.
- **Bottom left**, from the bottom up:
  - The meter, full width, 9 pt under the value.
  - The value with its label beside it, spacing 6. Recovery: `ScoreText(size: 42, percent: true)` + `RECOVERY`, meter in the band colour (`GoopScore.recovery.color(band:)`). Sleep: `93%` + `SLEEP`, meter in the sleep colour. Strain: `12.8` + `STRAIN`, meter in the strain colour on 0–21.
  - **HRV** (the existing `hrv` choice): `56` in `scoreWidgetHero`, `ms` in `unitSmall`, then `HRV`. In place of the meter it shows the range chip from `HRVSmallView` (within, above or below the host's range, or "Building baseline"), with the same colours and The Amber Is A Pattern Rule.
- **No data:** `No data yet` in `bodyMid`, `textSoft`, with the label under it in `labelWidgetSmall` and an empty track.

### 4.2 Small (158 × 158), all three

The setting "Sleep, Recovery, Strain" (`ScoreMetric.all`). Padding 14. Three rows stacked at the bottom, 9 pt apart, Sleep then Recovery then Strain. Each row is the value in `scoreWidgetList` with its label beside it, then its meter 4 pt under it. A stale badge sits top right. No header: the veil starts at the top so the rows read over the art.

### 4.3 Medium (338 × 158)

Padding 16 horizontal, 14 top and bottom.

- **Header row:**
  - Left: last night's bedtime and wake in `valueSmall`, white (`23:12 – 06:29`, from `day.sleep.bedtime` and `wakeTime`, `GoopFormat.time`), then `LAST NIGHT` beside it. With either time missing: `—` in `text2`, then `LAST NIGHT`.
  - Right, fresh: the data time and battery in `captionWidget`, `textSoft` (`14:16 · 64%`, from `WidgetData.timeLabel` plus `BandBattery.visible`, as today). Stale: the stale badge. No data: `No data yet` in `captionWidget`.
- **Spacer**, showing the ridge.
- **Score row:** three equal columns, 14 apart, Sleep, Recovery, Strain. Each column is `ScoreText(size: 28)` with its label beside it, then its meter 6 pt under it, the meter as wide as the column.

Measured at 28 pt: `73% RECOVERY` fits its 92-pt column. The widest column, `12.8 STRAIN`, ends 14.5 pt from the widget edge.

### 4.4 Large (338 × 354), new

Padding 16.

- **Header row** as the medium, plus `6:55 asleep` under the times in `captionWidget`, `textSoft` (`day.sleep.asleep_minutes` as `h:mm asleep`; left out when missing).
- **Spacer** (the night's skyline, the tallest view of it on the phone).
- **Score row** as the medium, at 28 pt. At 32 pt `STRAIN` runs into the margin, so the large uses the medium's size.
- **Rule:** 1 pt, white at 8 %, 14 pt under the meters.
- **Bottom row**, 14 pt under the rule:
  - Left: `SLEEP · 7 NIGHTS` in `labelMicro`, `iconMuted`, then `RidgeWeekBars` 6 pt under it. The bars hold the last seven `days` rows ending at `default_date`, each row's `sleep_performance` on 0–100. This caption names a chart rather than a value, so it stays above the chart (D2 governs value labels).
  - Right, right-aligned, 10 apart: `22:19` in `valueWidgetSide` with `BED BY` beside it (`WidgetData.bedtime`: the sleep plan's 100 % goal, shown only while the plan is `ok` and before its wake target; else `—`). Then `56` in `valueWidgetSide`, `ms` in `unitSmall`, and `HRV` beside them (`day.vitals.metrics.hrv_rmssd` when available, else `—` with no unit).

### 4.5 States

| State | When | Art | Values | Corner |
| --- | --- | --- | --- | --- |
| Fresh | `WidgetData.stale` false | Staged ridge, sheen, rim | Full strength | Data time and battery (medium, large) |
| One value missing | That score's value is nil | As fresh | `—` in `text2`, empty track for that score only | As fresh |
| Stale | `WidgetData.stale` | Grey ridge, no sheen or rim | 55 % | Stale badge with the age |
| Stale after a possible wake | `WidgetData.pastWake` | Grey ridge | 55 % | Stale badge with the scores' day (`Tue 10`) |
| No data | Paired, no cached snapshot | Grey ridge | `—`, empty tracks, no week bars | `No data yet` |
| Unpaired | `WidgetData.paired` false | Grey ridge | None | `GoopMark` at 40 % and `Open ghoops to pair` centred, as today |
| Placeholder | `placeholder(in:)` | Grey ridge | `.redacted(reason: .placeholder)` | None |

## 5. Lock Screen

iOS draws these in one vibrant tint. Every mark is white or an opaque grey (`Color(white: 0.45)` or `0.55`), never white at an opacity, as Apple asks. All three families keep `.widgetAccentable()` and `.privacySensitive()` on values. Stale dims values to 55 % and adds the clock symbol (10 pt). Unpaired and no data show `Open ghoops to pair` or `No data yet` in `bodyMid`, centred, as today.

### 5.1 Inline (beside the date)

System font, one line.

- With a bedtime from the sleep plan (`WidgetData.bedtime`): `moon.fill`, then `Bed by 22:19`.
- Without one: today's line, `Sleep 93% · Rec 73% · Strain 12.8`.
- Stale: the clock symbol replaces `moon.fill`, and the text dims. After a possible wake it reads `Scores from Tue 10`, as today.

The inline widget is a sentence, not a label and value, so D2 doesn't apply.

### 5.2 Rectangular (160 × 72)

Three rows, 3 pt apart:
1. `93%` in `valueLock` with `SLEEP` beside it in `labelLockRow`, left-aligned.
2. Last night's skyline, 30 pt tall and full width: `NightProfile` filled in `Color(white: 0.45)` with a 1.3-pt white line on top. The profile is the stage heights `NightRidgeArt` uses, smoothed with a Gaussian (σ 2.5 samples) over 140 samples. With no stages, it draws a flat line and `No data yet` over it.
3. Bedtime on the left and wake on the right in `valueLockTime`. In the centre is a `captionWidget` slot set by the existing "Extra line" setting (`LockExtraLine`): `none` shows `6:55 asleep`, `hrv` shows `HRV 56 ms`, and `bedtime` shows `Bed by 22:19`. Stale shows the clock and the age there instead.

### 5.3 Circular (72 × 72)

`AccessoryWidgetBackground` behind. The existing setting (`LockScoreMetric`: Recovery by default, Strain, Sleep or HRV) picks the value.

- **Sleep:** `93` in `valueLockHero` with `SLEEP` beside it in `labelLock`. Under it, 3 pt down, a 40 × 11 skyline (`NightProfile`, filled `Color(white: 0.55)`, 1-pt white line).
- **Recovery:** `73` with `REC` beside it. Under it, 5 pt down, a 34 × 3 meter, white on `Color(white: 0.28)`.
- **HRV:** `56` with `HRV` beside it, nothing under it.
- **Strain (D3):** `12.8` above a 34 × 3 meter on 0–21, with `STRAIN` under the meter. Beside the value it would need about 68 pt (34 for `12.8` at 22 pt, 2, and 32 for `STRAIN` at 8 pt), and the circle's usable width is about 60.
- Stale: the clock at the bottom right. After a possible wake the value is `—`, because the circle has no room for a day (issue #32).

## 6. Live Activity

### 6.1 Lock Screen (371 wide, 154 tall)

- **Ground:** a vertical gradient from `ridgeSky1` to `ridgeSky0` at 96 %, replacing `liveActivityFill`. `activityBackgroundTint(ridgeSky0.opacity(0.96))`. Keep the 1-pt white stroke at 8 % and `radiusLiveActivity`.
- **Padding:** 16 horizontal, 12 top and bottom.
- **Row 1 (40 tall):**
  - Left: the heart (`zone5`, or `text2` with no reading), then the bpm in `valueLiveActivityHR` and `bpm` in `legend`, `iconMuted`. Then, 12 pt along on the same baseline, the status from `LiveReadout` in `labelTiny` and its colour: `ZONE 4`, `ZONE —`, `NO HR` or `RECONNECTING`. The status moves up here from the zone meter's old place.
  - Right: the stopwatch in `strainLight` and the timer in `valueLiveStat` (`GoopActivityTimer`, unchanged).
- **Row 2 (36 tall, 4 under row 1):** the heart-rate trail (§6.4). Ended: the ended note in `bodySmall`, `textSoft`, two lines at most.
- **Row 3 (8 under row 2), D3:** three equal cells, `EST. STRAIN` (in `strainLight`), `EST. DAY STRAIN` and `TARGET` (with the mint check when `targetWithin`). They are separated by 1 × 23 `plotGrid` rules, as DESIGN.md "Live Activity with a target" sets out. Values are in `valueLiveStat` and labels **under** them in `labelMicro`, `iconMuted`. Beside their values the three need about 366 pt, and the row has 339 (measured at render). Ended: the first cell reads `STRAIN`. Without a target, the row has two cells, `EST. STRAIN` and `EST. DAY STRAIN`, as today.
- **Ended:** the sport symbol and name in `labelWorkoutTitle` replace row 1's heart. `ENDED` in `labelTimerPill` sits under the frozen timer.
- **Lost:** the bpm, heart and trail at 55 %. Estimates the phone computed stay at full strength.
- **Paused:** the timer behaves as today. The trail freezes, because no new readings arrive.

### 6.2 Dynamic Island compact

Unchanged from today: `GoopIslandLeading` (heart and bpm in `valueIsland`, or the sport symbol and `ENDED`) and the timer trailing. The keyline changes from `strain` to `ridgeRim`.

### 6.3 Dynamic Island minimal and expanded

- **Minimal (fits a 28-pt circle):** the trail at 22 × 12 with no fill and no dot. No reading: a flat `text2` line. Lost: at 55 %. Ended: the sport symbol in white.
- **Expanded (centre region):** padding 22 horizontal, 14 top, 16 bottom, rows 8 apart.
  1. The heart and bpm in `valueIslandHR` with `bpm` in `legend`. The stopwatch and timer in `valueLiveStat` on the right.
  2. The trail, 36 tall.
  3. The status in `labelTiny` on the left. On the right, the estimate in `valueIsland`, `strainLight`, with `EST. STRAIN` beside it in `labelMicro` (D2 fits here).

### 6.4 The heart-rate trail

`GoopHRTrail(trail:zones:readout:dot:)` in `ios/Shared/Goop/`:
- x spreads the 48 bins evenly over the width. y maps the lowest present bin to 85 % of the height and the highest to 12 %. With one value, or all equal, the line runs at mid-height.
- **Line:** 1.8 pt, round caps and joins. It is stroked with a horizontal gradient whose stop at each bin is that bin's zone colour (`Goop.zones[z]`), or `text2` where the zone is nil. A nil bin breaks the line, leaving a gap (The Missing-Is-Grey Rule).
- **Fill** under the line: the current zone's colour from 42 % to 0 %, or `text2` at 16 % with no zone.
- **Dot** at the last present bin: white, 8 pt, inside a 14-pt ring 2.5 pt wide in the current zone's colour (`readout.zoneColor`). No dot in the minimal view.
- **No reading yet** (`NO HR`): a 1-pt line in `text2` at 50 % along the bottom.
- **Lost:** the whole trail at `Goop.Opacity.stale`.
- **No trail in the state** (an older app's content, or `hrTrail` nil): the view draws today's `ActivityZoneMeter` in the trail's place, so nothing is blank.

## 7. The Live Activity heart-rate payload

### 7.1 Fields

`ActivityContentState` (GHealthCore) gains two optional fields:

```swift
/// The last 16 minutes of heart rate, oldest first, one mean bpm per 20-s bin; nil where no reading arrived.
public var hrTrail: [Int?]?
/// Each bin's zone (0–5) from the host's score_constants; nil without them or without a reading.
public var hrTrailZones: [Int?]?
```

- Both are optional, so content encoded without them still decodes (nil), and an older widget extension ignores them.
- `ActivityContentState.init(session:estimate:now:)` fills them from `session.samples` through a pure Core function, `HRTrail.bins(samples:now:count: 48, width: 20)`:
  - The bins end at `now`. Bin `i` covers `[now − (48 − i) × 20 s, now − (47 − i) × 20 s)`.
  - Each bin holds the rounded mean bpm of its samples, or nil.
  - Paused time and gaps give nil bins.
  - When the session has ended, the trail is nil.
- Zones: each present bin's zone comes from `StrainMath.zone(bpm:rest:maximum:zones:)`, with the same resting HR, maximum HR and zone floors `LiveEstimate.zone` uses. Without them every zone is nil and the trail draws in `text2`. The 48, 20 s and 16 minutes are drawing choices, not engine numbers.
- **Update cadence** is unchanged. `ActivityLiveStatus.update` already sends a new state only when it differs and at most every 2 s, and the bpm changes more often than the trail.

### 7.2 Size

- Apple caps a Live Activity's static and dynamic data at 4 KB combined. Apple's current ActivityKit pages (checked 2026-12-02: "Displaying live data with Live Activities" and "Starting and updating Live Activities with ActivityKit push notifications") don't state the number. The limit is widely documented from earlier Apple guidance, for example [Tanaschita, "Getting started with Live Activities"](https://tanaschita.com/activitykit-live-activities-swiftui/) and [Canopas, "Integrating Live Activity and Dynamic Island"](https://canopas.com/integrating-live-activity-and-dynamic-island-in-i-os-a-complete-guide). Budget to it anyway.
- Worst case for the new fields: 48 three-digit bins (`"188",` is 4 bytes each, about 192 bytes) plus 48 zones (about 96 bytes), or 48 nulls for each (about 240 bytes each). That is under 500 bytes in all.
- **Budget: the JSON-encoded `GoopActivityAttributes` plus `ActivityContentState` stay at or under 2,048 bytes in the worst case.** That case has every field set, 48 three-digit bins, 48 zones, the longest sport display name in the sport list and a 40-character `hostName` (host-name D3). A Core test enforces it (§12), leaving half of Apple's cap free.

## 8. What each surface reads

All from the cached snapshot in the App Group (`SnapshotStore`), through `WidgetData`, except the Live Activity, which reads its content state.

| Data | Source | Small | Medium | Large | Lock rect | Lock circ. | Inline |
| --- | --- | :-: | :-: | :-: | :-: | :-: | :-: |
| Sleep, Recovery and band, Strain | `snapshot.day` | yes | yes | yes | Sleep | yes | fallback |
| Stages for the art and skyline | `snapshot.sleep.hypnogram` via `NightRidgeNight(sleep:)` | art | art | art | skyline | Sleep | |
| Bedtime and wake | `day.sleep.bedtime`, `wakeTime` | | yes | yes | yes | | |
| Hours asleep | `day.sleep.asleep_minutes` | | | yes | extra line | | |
| Seven nights of Sleep | `snapshot.days.days[].sleep_performance` | | | yes | | | |
| Bed by | `day.sleep_plan` 100 % goal (`WidgetData.bedtime`) | | | yes | extra line | | yes |
| HRV and its range | `day.vitals.metrics.hrv_rmssd` | HRV | | yes | extra line | HRV | |
| Freshness | `WidgetFreshness` (`snapshot.freshness`, meta) | yes | yes | yes | yes | yes | yes |
| Battery | `BandBattery.visible(snapshot)` | | yes | yes | | | |
| Art seed and date | App Group `goop.background.seed`, `snapshot.default_date` | yes | yes | yes | | | |

The Live Activity reads `bpm`, `zone`, `hrState`, `strainEstimate`, `dayStrain`, `targetLow`, `targetHigh`, `targetWithin`, `elapsed`, `pausedTotal`, `isPaused`, `endedAt`, `hrTrail`, `hrTrailZones` and `hostName` (added by host-name HN2, `117bde00`; `endedNote` uses it once host-name C14 lands).

Put the presentation logic in GHealthCore so it can be tested: `RidgeWidgetModel(cached:paired:now:)` in `Presentation/`. It returns every string and fraction above (values, labels, header times, asleep text, bed-by, HRV, seven bars, corner text, the state of §4.5 and whether to draw the grey art). `WidgetData` keeps its role as the shared input. Views map the model to tokens and draw nothing they compute themselves.

## 9. Configuration

Kinds and intents stay. Only display strings and families change.

- **`ScoresWidget`** (`ScoresIntent`, parameter `metric`, default `.recovery`): the existing choices Recovery, Strain, Sleep, "Sleep, Recovery, Strain" and HRV apply to the small family. Medium and large ignore it, as today. `supportedFamilies` becomes `[.systemSmall, .systemMedium, .systemLarge]` while the flag is on (§10).
- **`LockScoresWidget`** (`LockScoresIntent`, parameters `metric` and `line`): unchanged. `metric` picks the circular widget's value. `line` picks the rectangle's centre caption (§5.2). The inline widget ignores both.
- **Gallery strings:** `ScoresWidget` keeps its name "ghoops scores", and its description becomes `Recovery, strain and sleep from ghoops` (host-name W1). `LockScoresWidget` keeps its strings.

## 10. Ship dark

- Recreate `ios/GHealth/App/GoopFeature.swift`:

  ```swift
  /// Features that ship dark: on in Debug, off in Release until their last step removes the flag.
  enum GoopFeature {
      #if DEBUG
      static let widgetsRidge = true
      #else
      static let widgetsRidge = false
      #endif
  }
  ```

- In `ios/project.yml`, add `- path: GHealth/App/GoopFeature.swift` to the `GHealthWidgets` target's sources, beside `GHealthWidgets` and `Shared`, as composite-sleep-plan step 1 did.
- With the flag off, every widget, the Live Activity and the island draw exactly as today, and `supportedFamilies` has no large. The new payload fields (§7) may land unflagged: no view reads them while the flag is off.
- The last step deletes the flag, every branch on it, and the replaced views: `HomeScoresView`, the old branches of `LockScoresView`, `HRVSmallView`'s old layout and `GoopLiveActivityView`'s old layout.
- `Goop.Color.widgetFill` stays while the old views exist. It is removed with them if nothing else reads it.

## 11. Identifiers that stay

- The widget kinds `ScoresWidget` and `LockScoresWidget`, and the `GHealthWidgets` bundle with `GoopActivityWidget`.
- `GoopActivityAttributes` and its fields. `ActivityContentState` only gains optional fields.
- The App Group and keychain group from the builder's identity file (`SharedAppGroup.id`, `SharedKeychainGroup`), the widget bundle ID `$(GHOOPS_BUNDLE_ID_PREFIX).app.widgets`, and the entitlements.
- The links `ghealth://today` (widgets) and `ghealth://activity` (Live Activity and island).
- The intents' types and parameter names (`metric`, `line`) and their raw values, so configured widgets keep their settings.
- The UserDefaults key `goop.background.seed`. Only its store moves (§3.1).

## 12. Tests and previews

**GHealthCore unit tests** (`make ios-core-test`):
- `NightRidgeNight(sleep:)` after the move: classic sleep gives nil, staged sleep gives stages, and a night without non-awake stages gives nil.
- `RidgeWidgetModel`: one test per row of §4.5, each asserting values, labels, corner text and the grey-art flag. Also:
  - a missing Recovery band (meter colour falls back the way `GoopScore.recovery.color(band: nil)` does);
  - seven nights with a gap;
  - bed-by hidden after the wake target;
  - HRV available and missing;
  - asleep minutes formatted as `h:mm asleep`.
- `HRTrail.bins`:
  - 48 bins, oldest first;
  - a bin's mean rounded;
  - an empty bin is nil;
  - a pause gives nil bins;
  - readings older than 16 minutes are dropped;
  - an ended session gives nil.
- Zones per bin: with constants, they match `StrainMath.zone` for each bin. Without them, all are nil.
- Decoding: `ActivityContentState` JSON without the new keys decodes with nil trail and zones.
- **Payload budget:** the worst case of §7.2 encodes to 2,048 bytes or fewer.
- The engine-number lint and `EngineNumberTests` pass unchanged. No engine constant appears in the new code.

**Previews** (Debug, `WidgetPreviewHost`): when `GoopFeature.widgetsRidge` is on, it shows the Ridge views at their real point sizes in this order:
- small (Recovery, all three, Strain, Sleep, HRV);
- medium;
- large;
- Lock rectangular (each extra line);
- the four circulars;
- inline.

Each view keeps the accessibility identifier it has today, and the new ones are `widget-ridge-large` and `widget-ridge-medium`. `-GHealthWidgetPreview <fixture>` covers fresh, stale, unpaired and the after-wake clock. Add `honest_missing` for one missing value, and a "no data" path (paired, no cache). The live previews (`-GHealthWidgetPreview live|live_target|live_no_zone|live_no_hr|live_stale|live_paused|live_ended`) draw the Ridge Live Activity, compact, minimal and expanded, and `LivePreview.make` fills `hrTrail` with a synthetic 16-minute ramp.

**UI tests** (`make ios-test`): extend `testWidgetsTour` and `testWidgetsAfterWake` with the Ridge views. Assert:
- `93% SLEEP` reads as one accessibility label per score (for example "Sleep, 93%");
- the stale badge text;
- `Open ghoops to pair` when unpaired;
- the large widget's `BED BY` and `HRV`.

Add `testRidgeLiveActivity`, which walks the live previews and asserts the status words and the ended note's host phrase. Capture every screen.

**Screenshots:** capture to `docs/goop/screenshots/widgets-ridge/` (fresh, stale, after-wake, unpaired, no data, honest-missing and each live state). Compare each with `mockups/screens/widgets-redesign-2.png` and record any difference in `acceptance.md`.

**Measure** (plan R3): the provider's render time and the extension's peak memory for the large family on the Simulator, recorded in `acceptance.md`. On the owner's phone they are measured again at install, with the owner present.

## 13. Appearances and other places

- **Tinted and clear Home Screens:** iOS desaturates the art because it is the container background. Meters and week bars are `.widgetAccentable()`. Values stay white. The art is not forced to full colour.
- **StandBy:** the container background is removed and the numbers stand alone on black. At night iOS tints them red. The layout must read without the art, and the previews include a no-background check.
- **The Live Activity elsewhere:** the compact and minimal views also appear in the Mac menu bar, CarPlay and the Apple Watch Smart Stack. The trail must read at 22 × 12 there, and the sport symbol after the session ends.

## 14. DESIGN.md changes (in the last step)

- The Cards-Take-The-Art Rule and The Tone-Not-Shadow Rule now say the widgets keep flat slate gradients. Change that to: "The widgets draw a slice of Night ridge as a removable background under a `ridgeLayer4` veil, with Home's sheen and rim when fresh and the grey no-data ridge when stale or empty (widgets-redesign-spec.md §3)."
- Add **The Label-Beside Rule**: "On widgets and the Live Activity, a label sits beside its value, after it, in small capitals on the value's baseline (`93% SLEEP`). Where it can't fit, it goes under the value, never above. Today that means the Live Activity's three-stat row and the Strain circular."
- Live heart rate: add the trail. Its line takes each moment's zone colour, a gap means no reading, and it is dimmed while lost.
- Components: list `RidgeLabelled`, `RidgeMeter`, `RidgeWeekBars`, `RidgeSlice` and `GoopHRTrail`. Replace "Widgets: `HRVSmallView`" with the Ridge widget views.
- Typography: add the seven styles of §3.4 under the fixed values.

## 15. Not chosen

On 2026-12-02 the owner saw two other directions and chose Ridge:
- **1 · Rings:** Home's dials nested in a dial well (`mockups/screens/widgets-redesign-1.png`).
- **3 · Cards:** Home's glass cards with seven-day bars and a zone-tinted live card (`mockups/screens/widgets-redesign-3.png`).

The boards stay for reference. Direction 3's week bars live on, in the large widget's seven nights of Sleep.

## 16. Open questions for the lead

Each has a recommended answer first. None blocks steps R1 to R5 of the plan.

1. **The two places where a label sits under its value (D3):** the Live Activity's three stats and the Strain circular. Recommended: accept them as specified. Alternatives: drop `EST. DAY STRAIN` from the live row so two labels fit beside their values, or abbreviate `STRAIN` to `STR` in the circular.
2. **`22:19 BED BY` and `56 ms HRV` in the large widget** read value-first, which follows D2 but is less usual than `BED BY 22:19`. Recommended: keep value-first everywhere, for one rule the owner can see working. Alternative: label-first for these two.
3. **The small widget's existing Strain, Sleep and HRV choices.** Recommended: keep them (D7), so the owner's configured widgets keep their setting. Alternative: offer only Recovery and all three, which resets any widget set to the others.

## 17. History

### 17.1 Owner and lead answers, 2026-12-02

1. **Direction:** the owner picked **2 · Ridge**, with one change. In the **medium** widget, each score's label sits **beside** its value, small and to the right, as in `93% SLEEP`. It doesn't stack above the value. The owner said: "on top it looks very weird". The same applies wherever a value carries a label on the Ridge widgets, unless the spec finds a size where it can't fit.
2. **Large Home Screen widget:** yes (lead).
3. **Background:** Night ridge only for now (lead).
4. **Recent heart rate to the Live Activity:** yes (lead).
5. **Small widget default:** Recovery, with "all three" as a choice in widget settings (lead).

## Lead answers and owner approval, 2026-12-02

- **The owner approved building Ridge** as `widgets-ridge-medium.png` shows it.
- **Lead answers to the spec questions:**
  1. Where a label can't fit beside its value (the Live Activity's three-stat row, the Strain circular), it goes under the value, never above. Accepted.
  2. The large widget's `22:19 BED BY` and `56 ms HRV` stay value-first.
  3. The small widget keeps its existing Strain, Sleep and HRV choices, so widgets already placed keep their setting.

## Lead answers to the R1–R7 builder, 2026-12-02

1. **R5 memory:** render the art slices at 2x, not the screen's 3x. The 20 MB stop line stays. The art is soft gradients, so 2x doesn't show. Measure again after the change, and stop if it's still over.
2. **§6.1, the live row without a strain target:** keep today's two cells, EST. STRAIN and AVG HR. EST. DAY STRAIN shows only when there is a target. This text replaces §6.1's "EST. STRAIN and EST. DAY STRAIN".
3. **The ended note** takes HN3's host-name copy.
4. **`HRVSmallView` logic** is copied into Core now, and the old copy goes in R9.
