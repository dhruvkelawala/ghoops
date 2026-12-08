# ghoops: live polish (issues #14 and #15)

Status: approved by the lead on 2026-11-30. The owner approved both parts of the prototype on 2026-11-30 (see "Owner decisions, 2026-11-30" at the end). Written 2026-11-22 against `main` at `b99a4e9`. It replaces the 2026-11-17 draft (`02f4719`), which covered only #14. This version keeps that draft's sweep and prototype, cuts what the fix does not need, and adds #15. The build plan is [live-polish-plan.md](live-polish-plan.md). The prototype is [mockups/live-polish.html](mockups/live-polish.html), rendered to `mockups/screens/live-polish-*.png`.

Three changes:
1. **A missing value on a coloured container** (#14). An activity row and the Home live row draw a missing Strain as a white `—` on Strain blue. The sweep in §1.2 found nine more places that draw a `—` in white or in colour.
2. **The ended Live Activity** (#14). For 15 minutes after End, the Lock Screen keeps its last bpm, a lit zone meter and `ZONE 4`, so it still looks live.
3. **The live session's length limits** (#15). A live session uses its own 1-minute minimum and 12-hour auto-end. The edit sheets read these limits from the Mac (`status.edit_limits`, #13).

Changes 1 and 2 are visible. They ship dark behind one flag, `GoopFeature.livePolish`, until the owner approves the prototype. Change 3 changes no screen while the Mac sends its limits, so it ships live.

## 0. Decisions

This spec extends [DESIGN.md](../../DESIGN.md) (The Missing-Is-Grey Rule, Live heart rate, The Mac's-Limits Rule), [live-hr-spec.md](live-hr-spec.md) §3 to §5, [activity-spec.md](activity-spec.md) §2 and §7, and [edit-limits-spec.md](edit-limits-spec.md) D7. Where they disagree, this spec wins.

| # | Decision | Reason |
| --- | --- | --- |
| D1 | **A missing value takes the colour out of its container.** A solid block (the 98×41 activity block, the live row's block, a `GoopWindowBar`) fills with a new token, `missingFill` (`#2A2E33`). A tinted badge fills with `neutral` at 15%. The `—` and any caption inside are `text2`, and a `—` never dims. | Grey is the sign of absence (The Missing-Is-Grey Rule). A missing ring shows only its track, and `missingFill` is the block's track. The vital chip already turns `neutral` at 15% when its value is missing (`GoopHealth.swift:15`). `text2` on `missingFill` is 5.7:1. |
| D2 | The symbol stays white. The detected effort's dashed border and the row's 2×26 end marker keep their colours. The block keeps its size. | The activity is known; only its value is not. Rows stay aligned. |
| D3 | One view, `GoopValueBlock`, draws the 98×41 block for activity rows and the live row. | Two copies of the block caused this bug. |
| D4 | **An ended Live Activity is a summary.** The sport's symbol and name replace the heart row. The timer pill freezes at the active time with `ENDED` under it, where `PAUSED` sits today. One sentence takes the place of the zone meter and zone label, at the same height. The bottom row keeps its final values. | Apple's guidance is to end at once and show a summary briefly (§7). A last bpm is not a summary: even greyed, `158` reads as a heart rate now. |
| D5 | The summary stays 15 minutes after the end, as today. A session too short to save still leaves at once. | activity-spec §2 already promises 15 minutes. Apple: "In most cases, 15 to 30 minutes is adequate." |
| D6 | The compact views show the sport symbol and `ENDED` once ended. | The Dynamic Island drops an ended Live Activity at once, but the Mac menu bar and Apple Watch's Smart Stack keep showing its compact views. |
| D7 | `GoopFeature.livePolish` gates changes 1 and 2. The app sets the ended state only when the flag is on, so the widget extension needs no flag. | The owner approves the prototype before Release shows it. |
| D8 | **A live session takes `active_min_minutes` and `active_max_minutes` from the cached snapshot's `status.edit_limits` when it starts, and keeps them in its saved file.** | It keeps its strain target the same way. Restore at launch runs before the snapshot loads, and a session's rule must not change partway through. |
| D9 | **Without limits** (no cached snapshot at START, an older Mac, or a session file saved by an older build) there is no minimum beyond one active second, and no Mac maximum. A refused upload shows as it does today: the row keeps `Your Mac could not save this activity.` | The issue's suggestion. The app keeps no copy of the Mac's numbers. START needs a cached snapshot for its day, so this case is rare. |
| D10 | The phone's own 12-hour recording span stays, as one named constant, `ActivitySession.recordingSpan`. It bounds the sample buffer (43,200 one-second samples), the session file and the Live Activity timer. It does not decide what the Mac accepts. A session ends at whichever comes first: the Mac's maximum or the recording span. | The phone must stop recording somewhere. Today's 12-hour literals mix the two meanings in six places. |
| D11 | Session start, pause, resume and end times are whole seconds. | Uploads carry whole seconds (`JSONCoding` writes RFC 3339 without fractions). The phone's active length then equals the Mac's to the second, so a session ended exactly at a limit is not refused. |

Rejected:
- **The heart row greyed under an `ENDED` word.** This was the issue's other option. A grey `158` still reads as a reading, and the reader must know that grey means ended.
- **`.default` dismissal**, which keeps the summary up to four hours.
- **A lighter grey block** (`neutral` at 15% over `activityRow`). Its `—` reaches only 3.7:1, and a translucent fill turns blue over the live row's gradient.
- **A blue tint at 15%.** It still says Strain in colour; only grey may say a value is absent.
- **Hiding the block.** The row's text would jump left.
- **Reading the limits on every tick** from the snapshot (as the estimator reads `score_constants`). Restore has no snapshot (D8).
- **No recording span without limits** (the issue's "no auto-end"). The buffer would grow without bound if a session were left running (D10).

## 1. Missing values (#14, part 1)

### 1.1 Code

- `GoopTokens.swift` gains `static let missingFill = SwiftUI.Color(goopHex: 0x2A2E33)` after `controlFill`, and `("missingFill", missingFill)` in `Goop.Color.all`. It shares `controlFill`'s hex and has its own role, as `tileBottom` does.
- New file `ios/GHealth/App/GoopFeature.swift`, in the shape the sleep-edit flag used (`git show fadc5fd:ios/GHealth/App/GoopFeature.swift`):
  ```swift
  enum GoopFeature {
      #if DEBUG
      static let livePolish = true
      #else
      static let livePolish = false
      #endif
  }
  ```
- New file `ios/GHealth/Components/Goop/GoopValueBlock.swift` holds:
  - `extension Goop { static func missing(_ value: String) -> Bool { GoopFeature.livePolish && value == "—" } }`. `—` is the sentinel `GoopFormat` returns for nil. Every site below asks this one function, so removing the flag later changes one line.
  - `struct GoopValueBlock: View` with `symbol: String`, `value: String`, `fill: Color`, `dashed = false` and `valueOpacity: Double = 1`. It is an `HStack(spacing: 10)` of `GoopSymbol(name: symbol, size: 22, color: .white)` and `Text(value).goop(.valueBlock)`, framed 98×41 in `RoundedRectangle(cornerRadius: Goop.Metric.radiusActivityBlock)`.
    - Missing: fill `missingFill`, value `text2` at opacity 1.
    - Not missing: fill `.clear` when dashed, else `fill`; value `text1` at `valueOpacity`.
    - Dashed: today's overlay, `strokeBorder(fill, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))`, missing or not.

### 1.2 Sites

Line numbers are at `b99a4e9`. Find each by the quoted code.

| # | Where | Missing when | Today | With the flag on |
| --- | --- | --- | --- | --- |
| B1 | Activity row block, Mac or ghoops workout: `GoopActivities.swift:73-77` | `workout.strain == nil` | white `—` on blue | `GoopValueBlock(symbol: activity.icon, value: activity.value, fill: activity.color, dashed: activity.dashed, valueOpacity: dimmed && !activity.projected ? Goop.Opacity.stale : 1)` |
| B2 | The same block, detected effort | as B1 | white `—` inside blue dashes | `missingFill` inside the dashes, grey `—` |
| B3 | The same block, main sleep | `day.sleep.timeInBedMinutes == nil` | white `—` on slate | as B1; the end marker stays slate |
| B4 | Home live row block: `GoopLiveRow.swift:11-14` | `activity.estimate?.strain == nil` | white `—` on blue | `GoopValueBlock(symbol: ActivitySport.sport(session.exerciseType).symbol, value: GoopFormat.number(activity.estimate?.strain, decimals: 1), fill: Goop.Color.strain)`; the row's gradient and outline stay |
| B5 | Strain sheet, Coverage bar: `StrainScreen.swift:54-58`, drawn by `GoopExplain.swift:23-27` | `strain.hrCoverage == nil` | white `—` and `HEART RATE RECORDED` on blue | In `GoopWindowBar`, when `Goop.missing(value)`: fill `missingFill`, value and caption `text2`. End marks, times and labels unchanged. |
| B6 | Sleep sheet, Last night bar: `SleepScreen.swift:188-191` | `sleep.timeInBedMinutes == nil` while a bedtime or wake exists | dark `—` and `IN BED` on slate | as B5 |
| B7 | Home DAY HEART RATE badge: `GoopCards.swift:91`, `:96` | `strain.avgHrBpm == nil` | blue `—` on blue | In `GoopMonitorCard`, whenever the badge shows `—`: fill `neutral` at 15%, `—` `text2`, no stale dimming |
| B8 | The same card while loading: `GoopCards.swift:92` (badge), `:99` (title) | Home is loading | `—` in the tint, in badge and title | badge as B7; the title's `—` `text2` |
| B9 | HEALTH MONITOR badge, building baseline: `GoopCards.swift:94` | no metric has a range yet | `—` in `neutral` | `—` `text2`; fill unchanged (already `neutral`) |
| B10 | Health screen status card, building: `GoopHealth.swift:60` | as B9 | `—` in `neutral` | `—` `text2` |
| B11 | Workout screen ACTIVITY STRAIN and AVERAGE HR: `WorkoutScreen.swift:105` | `strain` or `avgHrBpm` nil | blue or white `—` at 34 pt | `—` `text2`; the labels keep their colours |

B11 is not a container, but it shows the same missing Strain one tap from B1. The edit sheet already draws it this way (`GoopEditValues.swift:22`).

Checked and unchanged: the vital tile chip and HRV widget chip (they already turn `neutral`), the nap block (never missing), the Tonight bar (`inBedMinutes` is an `Int`), the Live Activity's STRAIN and AVG HR cells (`text2` since #12), `GoopChip` (callers draw it only with a value), score rings (track only), and widgets (no coloured block).

Found while sweeping, outside this issue: plain white `—` with no coloured container at `GoopHealth.swift:30` (vital tile value), `GoopCards.swift:144` (`GoopValue`) and `HomeScoresView.swift:32` (Home Screen widget). §8 proposes a follow-up issue.

### 1.3 VoiceOver

In `GoopActivity.rows` (`GoopActivities.swift:31`), the workout label reads `strain no data` when `workout.strain` is nil, instead of `strain —`. `no data` is the app's word (`GoopSpeech.duration`). This is not visible, so it ships without the flag. Sleep already says `no data`.

## 2. The ended Live Activity (#14, part 2)

### 2.1 What each surface shows

The values are the `live_ended` preview set (§4.2).

| Surface | Where it is seen after End | Shows |
| --- | --- | --- |
| Lock Screen view | Lock Screen, StandBy | **Top row** (48 tall, as today): `figure.boxing` 22 pt white and `BOXING` in `labelWorkoutTitle` white, left. Right: the timer pill frozen at `23:14` with `ENDED` under it in `labelTimerPill`. **Middle:** `Saved on your phone. Final Strain comes from your Mac.` in `bodySmall` `textSoft`, centred, at most two lines, laid over the meter and zone label, which are drawn hidden. **Bottom row:** unchanged (STRAIN `7.9`, wordmark, AVG HR `146`, or the three target cells). |
| Compact leading | Mac menu bar, Apple Watch Smart Stack | `figure.boxing` in `text1` and `ENDED` in `labelMicro` `text2` |
| Compact trailing | the same | the frozen `23:14` (today's code) |
| Minimal | nowhere: iOS removes the island at once | `figure.boxing` in `text1` |
| Expanded | nowhere: iOS removes the island at once | the top and bottom rows; no sentence, no status line |

With no Strain estimate (`live_ended_no_strain`), STRAIN reads `—` in `text2`, as #12 draws it, and the sentence is `Saved on your phone. Strain needs your Mac.` That reuses the live screen's `STRAIN NEEDS YOUR MAC` and promises nothing the Mac may not send.

| Session at End | Final content | Dismissal |
| --- | --- | --- |
| Saved | the ended state (flag on) or today's content (flag off) | `.after(end + 15 min)`, as today |
| Too short to save | today's content | `.immediate`, as today |

### 2.2 Model (GHealthCore)

- **`LiveReadout`.** `Heart` and `Status` each gain `.ended`. The initialiser gains `ended: Bool = false`. When it is true, `heart` is `.ended` and `bpm` and `zone` are nil, before #12's rules apply.
  - `statusText` is `ENDED`, `statusSpoken` is `Ended`, and `spoken` is `Ended`.
  - `chipText` and `chipSpoken` follow `statusText` and `statusSpoken`, as they do for every state but live.
  - The rest follows from nil `bpm` and `zone`: `value` `—`, no unit, not dimmed.
- **`ActivityContentState`** gains `public var endedAt: Date?`. Its initialiser leaves it nil. `readout(isStale:)` passes `ended: endedAt != nil`. Synthesized `Codable` decodes older content without the key as nil.
- New computed `public var endedNote: String?`: nil while `endedAt` is nil; otherwise the first sentence of §2.1 when `strainEstimate` is set, and the second when it is nil.

### 2.3 Views and the app

- **`GoopLiveActivityView`** (`ios/Shared/Goop/GoopLiveActivityView.swift`), with `let ended = readout.heart == .ended`:
  - Top row, left: when ended, an `HStack(spacing: 10)` holds `Image(systemName: ActivitySport.sport(attributes.exerciseType).symbol)` at 22 pt `text1` and `Text(attributes.displayName.uppercased()).goop(.labelWorkoutTitle).lineLimit(1).minimumScaleFactor(0.75)`. It is one accessibility element, labelled `attributes.displayName`, identifier `live-activity-sport`.
  - Pill: when ended, `Text(readout.statusText).goop(.labelTimerPill)` sits where `PAUSED` does, labelled `readout.statusSpoken`, identifier `live-activity-status`.
  - Middle, only with `showZone`: when ended, today's meter and zone label are `.hidden()` and overlaid with `Text(state.endedNote ?? "")` styled as §2.1, with `.multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.85)`, identifier `live-activity-note`. The status line under the meter is not drawn when ended.
  - The `LiveReadout` colour extension maps `.ended` to `text2` in `heartColor`, `valueColor` and `chipColor`.
- **`GoopIslandLeading`** and **`GoopIslandMinimal`** gain `var symbol: String`. When ended, leading shows `Image(systemName: symbol)` in `text1` and `Text(readout.statusText).goop(.labelMicro)` in `text2`, spacing 4; minimal shows the symbol in `text1`. Labels and identifiers are unchanged.
- **Widget** (`ActivityWidget.swift`) and **preview host** (`LiveActivityPreview.swift`) pass `symbol: ActivitySport.sport(context.attributes.exerciseType).symbol` (the host uses its `attributes`).
- **`ActivityLiveStatus.end`** builds the state as today, then sets `state.endedAt = session.end ?? now` when `saved && GoopFeature.livePolish`. This is the flag's only check for part 2.
- **Lint.** `hrword` in `scripts/goop_lint.py` becomes `re.compile(r'"(?:NO HR|RECONNECTING|ENDED)"')`, so views never write `ENDED` themselves. `"DAY ENDED"` (`StrainScreen.swift:55`) does not match, because the quote must come straight before the word.

## 3. Live-session length from the Mac (#15)

### 3.1 Today

| Where (`b99a4e9`) | Literal | Becomes |
| --- | --- | --- |
| `ActivitySession.swift:22` (elapsed cap), `:34` (`isActive` open end), `:37` (sample window) | `12 * 3600` | `recordingSpan` |
| `ActivitySession.swift:39`, `:69` (sample count and decode check) | `43200` | `Int(recordingSpan)` and `recordingSpan` |
| `ActivitySession.swift:50`, `:54` (`finish` result) | `>= 60` | `savable(at:)` |
| `ActivitySession.swift:51` (`finish` cap), `:57-58` (`enforceLimit`) | `12 * 3600` | the Mac's maximum and `recordingSpan` |
| `ActivityStore.swift:26` (session not saved for 12 h) | `12 * 3600` | `recordingSpan` |
| `ActivityController.swift:172` (auto-end) | `12 * 3600` | `limitReached(at:)` |
| `ActivityController.swift:208`, `:212` (restored session) | `>= 60` | `savable(at:)` |
| `GoopLiveActivityView.swift:55` (timer upper bound) | `12 * 3600` | `recordingSpan` |

`ActivityLiveStatus.swift:34`'s 15 minutes is the app's own display time and stays.

### 3.2 Rules

| | Limits known (D8) | No limits (D9) |
| --- | --- | --- |
| Saved at END | active time ≥ `active_min_minutes` | active time ≥ 1 s |
| Too short | `Too short to save.`, as today | only with no active second |
| Ends by itself | when active time reaches `active_max_minutes`, or `recordingSpan` after start | `recordingSpan` after start, as today |
| Its end time | the second the limit was reached, so active time equals the maximum | as today |

Active time is elapsed time minus pauses, as the Mac counts it (`internal/activities/activities.go:72-83`).

### 3.3 Code

- **`ActivitySession`** (`ios/GHealthCore/Sources/GHealthCore/Live/ActivitySession.swift`):
  - `public static let recordingSpan: TimeInterval = 12 * 3600`, documented as "The longest the phone records one session: its sample buffer and file. Not the Mac's limit (live-polish-spec D10)." Every row of §3.1 that says `recordingSpan` uses it.
  - `public private(set) var activeMin: TimeInterval?` and `activeMax: TimeInterval?`. The initialiser becomes `init(sport:now:cycleDate:limits: EditLimits? = nil, id:)` and sets them from `activeMinMinutes` and `activeMaxMinutes` × 60. They are encoded with `encodeIfPresent` and decoded with `decodeIfPresent`.
  - Whole seconds (D11): `init`, `pause(at:)`, `resume(at:)` and `finish(at:)` floor their time to the second.
  - `public func savable(at now: Date) -> Bool`: `elapsed(at: now) >= activeMin`, or `> 0` when `activeMin` is nil.
  - `public func limitReached(at now: Date) -> Bool`: false when ended; true when `now` is `recordingSpan` or more after `start`, or when `activeMax` is set and `elapsed(at: now) >= activeMax`.
  - `finish(at:)` also caps the end at the earliest second where active time reaches `activeMax`. It returns `savable(at:)` at the end.
  - `enforceLimit(at:)` finishes at `now` when `limitReached(at: now)`; `finish` applies the caps.
- **`ActivityController`**: `configure` and `updateRates` take `limits: EditLimits?` and keep it; `AppModel.swift:150` and `:365` pass `status.editLimits` from the snapshot they already pass the day from. `makeSession` passes it to the session. `tick` ends the session when `limitReached(at: now)`. `finishRestored` uses `savable(at: now)` in both places.
- **`ActivityStore.restoreSession`** and the widget timer use `recordingSpan`.

Nothing in the Live Activity or the widget extension needs the limits: the app ends the Live Activity when the session ends.

## 4. Fixtures

### 4.1 Debug set `missing_values`

`FixtureSet` gains `missingValues = "missing_values"`. It loads the fresh snapshot, then calls a new `public static func blankValueBlocks(_ snapshot: inout Snapshot)` in `FixtureLoader.swift`, which sets these to nil:
- `day.workouts[0].strain` (Kickboxing, 12:00 to 13:00);
- `day.sleep.timeInBedMinutes` and `sleep.timeInBedMinutes` (bedtime 23:12 and wake 06:29 stay);
- `day.strain.hrCoverage` and `day.strain.avgHrBpm`.

It also appends a detected effort to `day.workouts`: a copy of `day.workouts[0]` with `kind` and `category` `"detected"`, `id "effort-2026-03-10T09:05:00Z"`, `exerciseType nil`, `displayName "Detected effort"`, 09:05 to 09:40 (`elapsedMinutes 35`), and nil `activeMinutes`, `strain`, `trimp`, `hrCoverage`, `confidence`, `avgHrBpm`, `peakHrBpm`, `zonesMinutes`, `provider`, `source`, `original`, `edit`, `edited` and `notes`, with `merged` and `hrSeries` empty. The set exists to show every empty block at once, so its day is not self-consistent; `fixtures/v2/README.md` says so.

The live row (B4) uses the existing `-GHealthFixture engine_none -GHealthLiveFixture boxing_23m`, which has no Strain estimate.

### 4.2 Live Activity preview sets

`LivePreview` gains `liveEnded = "live_ended"` and `liveEndedNoStrain = "live_ended_no_strain"`. Each builds the `live` session (start now − 1394 s, 158 bpm at now), calls `session.finish(at: now)`, builds the state, then sets `endedAt = now`. `live_ended` keeps zone 4, Strain 7.9 and AVG HR 146. `live_ended_no_strain` has nil zone and Strain, and AVG HR 146. Both have `elapsed` 1394 and are not stale. The content keeps bpm 158; the readout hides it.

## 5. Tests

**GHealthCore** (`make ios-core-test`):
- `LiveReadoutTests.readoutKeepsHeartRateApartFromZone` gains three ended cases: `(158, 4, .live)`, `(158, nil, .reconnecting, stale)` and `(nil, nil, .none)`, each with `ended: true`. Each gives `.ended`, `—`, no unit, not dimmed, `ENDED` / `Ended`, and spoken `Ended`.
- New `endedContentReadsAsASummary`: `endedNote` gives each sentence of §2.1 and nil without `endedAt`. Content decoded from JSON without `endedAt` is not ended.
- `livePreviewsMatchTheirFixtures` gains the two §4.2 rows, `endedAt == now`, `elapsed == 1394` and their sentences.
- New `missingValuesBlankEveryBlock` (`ModelTests.swift`) decodes `preview/snapshot_fresh.json`, calls `blankValueBlocks`, and checks the §4.1 fields and that Recovery (73) is unchanged.
- New `liveSessionKeepsInsideTheMacsLength` (`ActivityTests.swift`), with the odd limits (5 and 150 minutes, decoded from `edits/odd_limits.json` as `EditLimitTests` does):
  - finished at 299 s it is not savable; at 300 s it is;
  - `limitReached` is false at 149:59 active and true at 150:00;
  - with a 10-minute pause before, `enforceLimit` at start + 175 min ends it at start + 160 min, with `elapsed` exactly 9000 s.
- New `liveSessionWithoutLimits`: a session with nil limits is savable at 1 s, not at 0.6 s, and `limitReached` turns true only at `recordingSpan` after start.
- New `liveSessionTimesAreWholeSeconds`: a session started at `t + 0.7` starts at `t`; a pause at `t + 10.4` starts at `t + 10`. The uploaded JSON's start, end and pauses give the same active seconds as `elapsed`.
- The existing `sessionTimingLimitsAndRestore` passes `limits: reportedEditLimits()` to its sessions. Its expectations do not change. A session file without `activeMin` and `activeMax` restores with both nil.

**UI** (`ios/GHealthUITests/GHealthUITests.swift`):
- New `testMissingValueBlocks` (Debug, so the flag is on):
  - `-GHealthFixture missing_values`. Labels: `workout-link-7000000000000000002` is `Kickboxing, strain no data, 12:00 to 13:00`; `workout-link-effort-2026-03-10T09:05:00Z` is `Detected effort, strain no data, 09:05 to 09:40`; `sleep-activity-link` is `Sleep, no data in bed, 23:12 to 06:29`. Capture `missing-home` (activities) and `missing-home-2` (monitor cards).
  - Open the Kickboxing row, capture `missing-workout`. Open the Strain sheet's info and the Sleep sheet's info as `testExplanationSheets` does, and capture `missing-strain-window` and `missing-night-window`.
  - `-GHealthFixture engine_none -GHealthLiveFixture boxing_23m`, minimise, capture `missing-live-row`.
- New `testLiveEnded`: record the height of `live-activity-view` in `-GHealthWidgetPreview live`. Then for `live_ended` and `live_ended_no_strain`:
  - inside `live-activity-view`, `live-activity-bpm` and `live-activity-zone-meter` do not exist; `live-activity-sport` is `Boxing`; `live-activity-status` is `Ended`; `live-activity-note` is the set's sentence;
  - the view's height equals `live`'s within 0.5 pt;
  - `live-island-bpm` and `live-island-minimal` are `Ended`;
  - capture `live-ended-<set>` and `live-ended-<set>-island`.
- The existing `testActivityFlow` still shows `Too short to save.` for a 2.5 s session; the fresh fixture's limits now reach the session through `updateRates`.
- XCUITest cannot see colour, so the plan compares each capture with the prototype.

**Lint** (`scripts/goop_lint_test.py`): `Text("ENDED")` fires `hrword` once; `Text("DAY ENDED")` fires nothing.

## 6. Rule text, applied when the flag comes off

These change only in the plan's Enable step, after the owner approves:

**DESIGN.md:**
- Frontmatter `colors`: `missingFill: "#2A2E33"` after `liveActivityFill`.
- Named Rules, after The Missing-Is-Grey Rule:
  > **The Missing-Block Rule.** A missing value takes the colour out of its container, and never removes the container. A value block (the 98×41 activity block, the live row's block, a `GoopWindowBar`) fills with `missingFill`, its empty slot, as a missing ring shows only its track. A tinted badge fills with `neutral` at 15%. The `—` and any caption inside are `text2`, and a `—` never dims. The symbol, the dashed border and the row's end marker keep their colours, because the activity is known. `GoopValueBlock` draws every 98×41 block.
- Signature: `GoopActivitiesCard / GoopActivityRow / GoopLiveRow` gains `/ GoopValueBlock`.
- Live heart rate, after Paused:
  > - **Ended** (a saved session, for 15 minutes after the end): the sport's symbol and name replace the heart row; the timer pill freezes with `ENDED` under it; `Saved on your phone. Final Strain comes from your Mac.` (or `Strain needs your Mac.` without an estimate) takes the meter's place at the same height; the bottom row keeps its final values. The compact views show the symbol and `ENDED`.
- The Live Reading Rule's last sentence names `NO HR`, `RECONNECTING` or `ENDED`.
- Null value: "A null ring shows the track only, and a null value in a coloured block shows its empty slot (The Missing-Block Rule)."

**activity-spec.md** §2 step 6 item 3 and §7 On End: the summary of §2.1. §7 content state: `endedAt?`. The #15 text (§2 Too short, §3 auto-end, §6.1 sample cap, §6.2 restore) changes in the #15 step, because that ships live.

**spec.md** §5.9 row-kind table: the "`strain` or `—`" cells become "`strain`, or `—` on `missingFill`".

## 7. References

| Pattern | From | Used for |
| --- | --- | --- |
| A live workout card shows heart rate and elapsed time | WHOOP support, *How to Use the WHOOP iOS Widgets* (published 2026-04-27): Live Activities show "Heartrate" and "Elapsed time of the activity" as always visible. | Elapsed time stays in the ended view; heart rate leaves once it is no longer live. |
| Say in words why a Strain is missing | WHOOP shows "There wasn't enough HR data during this activity to calculate your strain" in place of a number (r/whoop, *not enough HR data during this activity*). | `Strain needs your Mac.`; VoiceOver `no data` |
| End at once and show a summary briefly | Apple HIG, Live Activities: "showing a summary may only be relevant for a brief time after it ends … In most cases, 15 to 30 minutes is adequate." | D4, D5 |
| A finished workout leads with what was done | Apple Watch Workout: "Tap End … and view the workout summary" (Apple Support). | sport, frozen time, final STRAIN and AVG HR |
| Compact views carry an ended activity off the phone | Apple HIG: after it ends, a Live Activity "remains for up to four hours" on the Lock Screen, in the Mac menu bar and in the watchOS Smart Stack. | D6 |
| A missing value empties its container | ghoops: a null ring shows its track (DESIGN.md); a missing vital chip turns `neutral` (`GoopHealth.swift:15`). | D1 |

No public source shows WHOOP's, Oura's or Garmin's Live Activity after it ends, so nothing here copies one.

## 8. Calls for the lead

1. The ended Live Activity is a summary (D4), not the heart row greyed.
2. Two fills for a missing value (D1): the dark `missingFill` slot for blocks and `neutral` at 15% for badges.
3. B11, the workout screen's coloured `—`, is in scope.
4. The ended sentences (§2.1).
5. Without limits, a session saves from one active second, with no Mac maximum (D9).
6. The 12-hour recording span stays as the phone's own bound (D10).
7. Session times become whole seconds (D11).

The owner approves the prototype (part 1 and part 2) before the Enable step. #15 needs no owner decision. Only the phone changes; the Mac is unchanged.

Follow-up, not in these issues: an issue for the three plain white `—` in §1.2, with the same fix.

## Owner decisions, 2026-11-30

- **Both parts approved:** the grey block for a missing value, and the summary on the ended Live Activity.
- **Copy: `WAITING FOR MAC` becomes `PENDING`.** This covers every place the app shows it: activity rows (`GoopActivities.swift`) and the Journal card (`JournalCard.swift`). The owner's reason: the label is too long, and ghoops may one day run on a server that isn't a Mac (#1). `SAVING` stays as it is.
- The other "your Mac" sentences in the app stay for now, because they are true while ghoops runs on a Mac. A wording sweep goes with #1 (self-hosting).

