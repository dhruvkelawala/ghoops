# ghoops: rate how hard each session felt (issue #28)

Status: final. The lead approved it on 2026-11-22 (§13). Build R1 to R4 dark; R5 waits for the owner's mockup approval, R6 for 14 rated sessions in one category. Written 2026-11-22 against `main` at `b99a4e9`. #18 (ADD and START) has landed. The build plan is [effort-rating-plan.md](effort-rating-plan.md). The mockup is [mockups/effort-rating.html](mockups/effort-rating.html), rendered per screen in `mockups/screens/effort-rating-<key>.png`.

**2026-11-30: approved, owner, 2026-11-30, direction 2 with coloured bars (§14.8).** The owner saw the built sheet (R3) and said "This UI sux." §14 has four quicker sheets; the owner chose the meter with zone-coloured bars. R3b built it, R4 handed it off and R5 turned it on. §3.2 and §6 still describe the list sheet that R3 built; the shipped sheet is §14.2 direction 2 as adapted in §14.8, and DESIGN.md has its rules.

The owner rates a session 0 to 10 after it ends. ghoops stores the rating on the Mac beside the session and shows it on the workout page. **Nothing uses it yet.** Strain, every score and `score_version` stay as they are. Once enough sessions are rated, a later check compares Strain with the ratings, by category (§9).

[strain-model-research.md](../v2/strain-model-research.md) §4 and §7 give the reason. No public method fixes Strain for lifting or boxing from heart rate alone. The one validated check that needs no reference device is a 0 to 10 rating of the whole session (Foster's session RPE).

**Mockup keys.** Example values in the style of the test data.

| Key | Screen |
| --- | --- |
| `ask` | Right after END BOXING: the workout page opens and the rating sheet opens over it, nothing chosen |
| `chosen` | The same sheet with 7 chosen; `SAVE RATING` is enabled |
| `rated` | The workout page after saving: `HOW HARD IT FELT` reads `7 · Very hard` |
| `unrated` | A band-recorded session nobody rated: the row reads `Rate` |

## 0. Precedence and decisions

This spec extends [contract.md](../v2/contract.md) §3, §5.8, §5.11 and §7.2, [data.md](../v2/data.md) "ghoops activities", [instant-saves-spec.md](instant-saves-spec.md) and [DESIGN.md](../../DESIGN.md). Where they disagree, this spec wins for ratings.

| # | Decision | Reason |
| --- | --- | --- |
| D1 | A rating is a whole number from 0 to 10 on Foster's modified CR-10 scale, shown with Foster's words. | The research's check is built on it ([S14] in the research). Garmin and Apple both use 1 to 10; Foster's 0 means rest. |
| D2 | The rating is optional. A session always saves without one, and nothing waits for it. | Owner default for tonight. |
| D3 | It feeds nothing now: no score, no Strain, no recompute, no `score_version` change, nothing in `brief`. | Garmin says the same of its rating: it does "not feed into training or performance metrics" [garmin]. The check in §9 decides whether anything should change. |
| D4 | The Mac stores ratings in `activities-v2.enc`, in a new `ratings` array keyed by workout id. It is separate from activity edits. | A rating describes how the session felt, not the band's record. RESTORE BAND'S VERSION keeps it. The edit PUT and its `if_updated_at` stay as they are. An app build that predates ratings cannot wipe one by saving an edit. |
| D5 | Where: a `HOW HARD IT FELT` row on the workout page of every recorded and ghoops session, which opens the rating sheet. | One sheet and one entry point. The sheet needs no heart-rate read, so it works when the Mac can't be reached. Apple changes a rating from the workout summary [apple]. |
| D6 | Asked once: right after END and right after ADD, the workout page opens as today and the rating sheet opens over it by itself. × skips. Nothing asks again: no banner, badge or reminder. | Apple asks when the workout ends [apple]; Garmin asks after the workout [garmin]. The issue says "ask once, never nag, allow skipping". |
| D7 | The Edit sheet and the ADD sheet don't change. | The issue suggested both. The workout page row covers editing, and asking after ADD covers adding. Adding a row to both sheets would give one value three entry points. |
| D8 | Ratings use the edit horizon: the Mac's edit lookup and `horizon_days`. Outside it, the row shows a stored rating without a chevron, and an unrated session shows no row. | No new limit. Recall of an old session is not a valid rating anyway. |
| D9 | `status.edit_limits.rpe_scale` (`"cr10"`) names the scale. The app offers ratings only when it is present. | It tells the app the Mac takes ratings and which words belong to the numbers. An older Mac omits it. |
| D10 | Detected efforts can't be rated: their ids change. Naming one makes a ghoops session, which can. | Same reason activity edits refuse `effort-` ids. |
| D11 | The app can change a rating but not remove it. The CLI removes one. | A wrong tap is fixed by choosing again. Removing is rare; it doesn't earn a button. |
| D12 | No precondition: the last write wins. | One value with nothing to merge. A replayed PUT sets the same value. |
| D13 | The UI ships dark behind `GoopFeature.effortRating`. The Mac route and the CLI land first, unflagged. | AGENTS.md: unfinished features ship dark; routes may land early. |

Rejected:
- **`rpe` inside the activity edit.** RESTORE would wipe the rating, and a PUT from an older app build, which never sends `rpe`, would too.
- **`rpe` in the ADD POST body.** A ghoops session would then hold its rating in two places.
- **A rating row inside the Edit and ADD sheets.** Both need the Mac's heart rate to open (§1).
- **A slider or a strip of 11 numbers.** DESIGN.md has no slider ("Not in the system: toggles, steppers and sliders"). Eleven cells across 358 pt are 30 pt wide, under the 44 pt minimum. (Revisited on 2026-11-30 in §14: two rows of numbers are 55 pt wide or more, and a slider-like meter is direction 2.)
- **Borg's 6 to 20 scale.** WHOOP's Strain scale is "inspired by" it [whoop-strain], but session RPE is validated on CR-10.
- **Garmin's second question** ("how you felt", a smiley [garmin]). The check doesn't need it.
- **Zone colours on the rows.** They mean heart-rate zones only (The Score Owns Its Colour Rule).

## 1. Facts this design relies on

Line numbers are at `b99a4e9`. `A/` is `ios/GHealth/`, `C/` is `ios/GHealthCore/Sources/GHealthCore/`.

- **END opens the workout page.** `ActivityController.finish()` calls `onSaved`; `AppModel.configureActivity()` (`A/App/AppModel.swift:140-148`) waits 350 ms, then pushes `.workout(id: "goop-<id>", date:)`.
- **ADD opens the workout page.** `AddActivitySheet.add()` (`A/Live/AddActivitySheet.swift:131-143`) submits the change, dismisses and pushes `.workout(id: "goop-<draft.id>", date:)`.
- **The Edit and ADD sheets need the Mac to open.** Both load heart rate first, and show `Needs a connection to your Mac` when they can't (`A/Edit/EditSheet.swift:79`, `:142-164`; `AddActivitySheet.swift:80`, `:119-130`).
- **Live uploads go before queued changes.** `ChangeQueue.drain` calls `uploads()` before it sends any change (`C/Changes/ChangeQueue.swift:58`). The queue sends changes in order. A rating on a session that is still uploading waits behind the upload.
- **Locks.** `lockedWorkouts` is every target of a pending change (`A/App/InstantChanges.swift:6`). A locked local session is replaced by its change's patch on screen (`InstantChanges.swift:35`).
- **The store writes named arrays.** `Store.save` rebuilds the file from `Activities`, `Edits` and `SleepEdits` (`internal/activities/activities.go:233-255`). A new array has to be added there, or the next write drops it.
- **The edit lookup.** `Engine.EditTarget` (`internal/score/edits.go:35-51`) finds a recorded or ghoops entry whose original `cycle_date` is inside the horizon. 404 otherwise.
- **The engine gets the book in five places**: `internal/cli/read_v2.go:34`, `internal/serve/server.go:196`, `internal/cli/edit.go:74` and `:103`, `internal/cli/sleep_edit.go:85`, plus the two edit routes (`internal/serve/edits.go:73`, `sleep_edits.go:73`).
- **`GoopChoiceRow`** (`A/Components/Goop/GoopTaskSheet.swift:64-83`) leads with an SF Symbol in a 34 pt slot. Sport and effort lists stack these rows with no gap.

## 2. What others do

| App | When it asks | Scale and words | Can you change it? | Does it feed a score? |
| --- | --- | --- | --- | --- |
| **Garmin** (watch self evaluation) [garmin] | After a completed workout, on some activity profiles | 1 to 10 "how hard the workout was", then a smiley for how you felt | Uploaded "as part of the activity" | "do not feed into training or performance metrics" |
| **Apple Watch** [apple] | When you tap End: "Turn the Digital Crown to indicate your effort, then tap Done" | 1 to 10, grouped Easy, Moderate, Hard and All Out [sun] | "tap Effort, then make a change" in the summary | Yes, Training Load (the formula isn't published) |
| **WHOOP** [whoop-rpe] | Doesn't ask. Its articles explain RPE and say Strain replaces it. | Strain's 0 to 21 is "inspired by" Borg's 6 to 20 [whoop-strain] | — | — |
| **Oura** | No public description of a session rating was found. | — | — | — |
| **Foster's session RPE** [haddad] | About 30 minutes after the session (research [S18]) | 0 Rest, 1 Very, very easy, 2 Easy, 3 Moderate, 4 Somewhat hard, 5 Hard, 7 Very hard, 10 Maximal; 6, 8 and 9 have no word | — | Rating × minutes is the session load |

**Borrowed:** Apple's moment (at the end) and its way back (from the session's page); Garmin's promise that the rating changes no metric; Foster's numbers and words. ghoops asks at the end rather than 30 minutes later, because that is when the phone is in hand. A rating can be changed for as long as the session can be edited.

## 3. The app

### 3.1 The row on the workout page (`rated`, `unrated`)

A `GoopRow`, 16 from the screen edges, 14 below the `MAX HR` / `DURATION` line and 8 above the zone rows. Id `workout-rating-row`.

| Session | Row |
| --- | --- |
| Rated, inside the horizon | `HOW HARD IT FELT`, value `7 · Very hard` (`GoopRowValue`), chevron. Tap opens the sheet. |
| Unrated, inside the horizon | `HOW HARD IT FELT`, value `Rate` in `bodySmall` `text2` (as ADD's `Choose`), chevron. |
| Rated, outside the horizon | The value, no chevron, not a button. |
| Unrated, outside the horizon | No row. |
| Detected effort; a live session the Mac refused; flag off; no `rpe_scale` | No row. |

A session still uploading after END can be rated: its row shows, and the change waits behind the upload (§1). A pending change on the session doesn't lock the row, unlike the pencil: a rating has no precondition, and the queue sends changes in order. (Found in R3: the ADD change is still pending when the ask opens, so a lock would hide the sheet whenever the Mac can't be reached.)

- The value is words with a number inside, so it is Nunito (The Two Voices Rule). For 6, 8 and 9 the value is the number alone.
- The row sits above the zones so it is on the first screen, next to the Strain it will be checked against.
- VoiceOver: "How hard it felt, 7, very hard. Button." Unrated: "How hard it felt, not rated. Button."

### 3.2 The rating sheet (`ask`, `chosen`)

**Superseded 2026-11-30.** The built sheet is direction 2, the effort meter (§14.2, §14.8). The meter's rules are in `DESIGN.md`. The text below describes the first list sheet, kept for history.

A `GoopTaskSheet` titled `HOW HARD IT FELT`, × on the right (`rating-close`), large detent, grabber. Container id `rating-sheet`. From the top:

1. **Prompt**, `bodyMid` `legendText`, 4 below the header: `How hard was the whole session?`
2. **Eleven rows**, 12 below, 0 at the top to 10 at the bottom, no gap: `GoopChoiceRow` with a number in place of the symbol (§6). Number in Sofia `valueRow` (23), `textSoft`, or `strainLight` when selected. Title: Foster's word in uppercase (`REST`, `VERY, VERY EASY`, `EASY`, `MODERATE`, `SOMEWHAT HARD`, `HARD`, `VERY HARD`, `MAXIMAL`). Rows 6, 8 and 9 have no title. No note. Ids `rating-0` … `rating-10`.
3. **Footnote**, `bodySmall` `text2`, 16 below the rows: `Your rating stays on your Mac. It doesn't change Strain.`
4. **Commit**, pinned: `checkmark` + `SAVE RATING` (`rating-save`). Disabled at 40% until a row is chosen and differs from the stored rating.

The stored rating, if any, is selected when the sheet opens. Tapping a row selects it; tapping the selected row keeps it. The eleven rows (572 pt) fit without scrolling at the default text size on a 6.1-inch phone; at larger sizes the content scrolls as every task sheet does.

× or a swipe closes without saving and without a question.

### 3.3 Asking once (`ask`)

- `AppModel` gains `ratingPrompt: String?`, a workout id held in memory only.
- It is set when END saves a session (`activity.onSaved`) and when ADD submits, just before the push, if the flag is on and `edit_limits.rpe_scale` is `"cr10"`.
- `WorkoutScreen`, on appear, finds `ratingPrompt == id`, clears it and opens the sheet after the push settles (350 ms, as the push itself waits).
- Nothing else sets it. Naming a detected effort, editing, merging and opening a session from Home or Strain never ask. A relaunch never asks. Band-recorded sessions are never asked; their row is the way in.

### 3.4 Saving

A rating is one more change in the pending-changes queue (instant-saves-spec §2).

| Moment | Screen |
| --- | --- |
| Tap `SAVE RATING` | The sheet closes. The row shows the new value at once. |
| Saving (after 0.6 s) | The Home row shows `SAVING`, as for any change on that session. |
| Waiting | The workout page shows the existing strain banner, `Saved on your phone. It will be sent to your Mac when it can be reached.` (`change-waiting-banner`). Home shows `WAITING FOR MAC` and its waiting banner. |
| Settled | The Mac's body replaces the overlay. Nothing else changes: no score is `UPDATING`, because none depends on the rating. |
| Refused | The old value comes back with a `NOT SAVED` banner (§3.5). |

- **Kind** `rate`. **Request** `PUT /v2/ratings/<id>` with `{"rpe": n}`. **Targets** `[id]`. **`cycleDates`** `[cycle_date]`. **Patch** upserts the displayed workout with `rpe` set; `updating` is empty.
- **Replays are safe.** The same PUT twice stores one rating.

### 3.5 Errors, in ghoops' own words

| Case | What the owner sees |
| --- | --- |
| The Mac refuses (400) | `NOT SAVED`: `Your Mac couldn't save your rating for Boxing. It's back as it was.` |
| The session is gone or outside the horizon on the Mac (404) | `NOT SAVED`: `Boxing changed on your Mac. It's back as it was.` (the existing default sentence) |
| The Mac can't be reached | The change waits (§3.4). |
| The phone can't write its waiting changes | #24's `ErrorCopy` with a new `Save rating` context, inside the sheet: `ghoops couldn't save your rating on this phone. Try again.` The sheet stays open. |

Banners follow instant-saves §6: `change-rollback-banner` on the page, `change-rollback-banner-<n>` on Home.

### 3.6 Accessibility

- Rows: "7, very hard"; "6"; selected rows add the selected trait, as every `GoopChoiceRow`.
- At accessibility sizes the rows grow with their text, and the sheet scrolls. The row on the workout page wraps its value under the label as `GoopRow` does.
- `testAccessibilityTour` adds the sheet at AX5.

## 4. The Mac

### 4.1 Data model

`activities-v2.enc` gains a top-level array. `version` stays 1.

```json
"ratings": [ { "id": "7300000000000000101", "rpe": 7, "updated_at": "2026-03-12T09:00:00Z" } ]
```

| Field | Type | Rule |
| --- | --- | --- |
| `id` | string | A recorded id or `goop-<uuid>`. One rating per id. |
| `rpe` | int | 0 to 10. |
| `updated_at` | Time | Set on write. A PUT with the stored value changes nothing and writes nothing. |

- **Applies** when the id is a visible workout. A hidden, absorbed or missing entry keeps its rating stored and ignored (an orphan). Restoring or unmerging brings it back with its rating.
- **Merge** doesn't move ratings. The absorber shows its own.
- **Permanent delete** of a ghoops activity removes `goop-<uuid>`'s rating, in the same write that removes its edit.
- **Retention.** Dropped 400 days after `updated_at` on the next write, as edits.
- **Lock.** Written under `activities.lock`, atomically with the rest of the file. `collect` never touches it.
- **Older binaries.** A Mac binary from before this change rewrites the file without `ratings`, so rolling the Mac back loses them. Install the Mac forwards only.

### 4.2 The workout object (contract §5.8)

A new field on every workout object, in `day.workouts`, `snapshot` and `workouts`, after `notes`:

| Field | Type | Rule |
| --- | --- | --- |
| `rpe` | `int?` | The stored rating for this id; null when none, and always null for detected entries. |

`brief` doesn't change. No score reads `rpe`.

### 4.3 `status.edit_limits` (contract §5.11)

| Field | Type | Rule |
| --- | --- | --- |
| `rpe_scale` | string | `"cr10"`: `rpe` is a whole number from 0 to 10 on Foster's modified CR-10 scale. Added 2026-11-22; absent on older Macs, and then the app offers no rating. |

The range is schema, like Strain's 0 to 21, so the app may hold it. `ReportedLimits().RPEScale` is the constant `RPEScale = "cr10"` in `internal/activities`, beside `RPEMin = 0` and `RPEMax = 10`.

### 4.4 Routes

**`PUT /v2/ratings/<id>`.** Bearer authentication, `application/json`, at most 64 KiB, no query string. Body `{"rpe": 7}`; unknown keys are ignored.

| Check | Result |
| --- | --- |
| `id` empty, holds `/`, or starts with `effort-` | 400 `invalid_request`, `Invalid edit field: id.` |
| body not a JSON object | 400, field `body` |
| `rpe` missing, null, not a whole number (`7.5`, `"7"`), below 0 or above 10 | 400, field `rpe` |
| `id` not found by the edit lookup (§1): not a recorded or ghoops entry, or its original `cycle_date` outside the horizon | 404 `not_found` |
| the stored rating already has this `rpe` | 200 with the stored rating, `updated_at` unchanged |
| otherwise | stored; 200 |

`7.0` counts as a whole number. Response 200: envelope, `kind: "rating"`, `id`, `rating: {id, rpe, updated_at}`.

**`DELETE /v2/ratings/<id>`.** 200 with `rating: null`; 404 when none is stored. No lookup and no horizon, as `DELETE /v2/edits/<id>`. A body is `invalid_request`.

**Transport.** `/v2/ratings/<id>` takes `PUT` and `DELETE`; a 405 sets `Allow: PUT, DELETE`. `/v2/ratings` and `/v2/ratings/` are `not_found`. Logs carry method, path, status and duration only.

The phone refreshes after a 200 as for edits. The response carries no recomputed scores, since none change.

### 4.5 CLI

Same code path as HTTP, schema-2 JSON, `kind: "rating"`:

| Command | Effect |
| --- | --- |
| `ghoops activity rate --id ID --rpe N` | As PUT. |
| `ghoops activity rate --id ID --clear` | As DELETE. |

Exactly one of `--rpe` and `--clear`, else usage exit 2. `ghoops workouts` shows `rpe` on every row, so no list command is added.

## 5. GHealthCore

- **Models.** `Workout.rpe: Int?`. `EditLimits.rpeScale: String?`. Both decode as nil from an older Mac.
- **`EffortScale`** (`C/Edit/EffortScale.swift`, pure):
  - `supported(_ limits: EditLimits?) -> Bool`: `rpeScale == "cr10"`;
  - `values`: `0...10`, the CR-10 range (schema; a lint allow marker names contract §5.11 if `enginenumber` flags it);
  - `word(_ rpe: Int) -> String?`: Foster's word, nil for 6, 8 and 9;
  - `rowValue(_ rpe: Int) -> String`: `7 · Very hard`, or `6`;
  - `spoken(_ rpe: Int) -> String`: `7, very hard`.
- **Requests.** `RatingBody {rpe: Int}`. `EditAPI.putRating(id:_:)`, in `APIClient` and `FixtureEditAPI`. The app sends no DELETE.
- **Changes.** `PendingChange.Kind.rate`; `Request.putRating(String, RatingBody)`; `ChangeBuilder.rate(_ workout:, rpe:, serverURL:, now:)` builds §3.4's change. `RollbackNotice.text` for `.rate`: the 404 sentence is the default one; any other refusal is `Your Mac couldn't save your rating for <name>. It's back as it was.`
- **Errors.** `ErrorCopy.Context.saveRating`: `ghoops couldn't save your rating on this phone. Try again.`

## 6. DESIGN.md changes

**Superseded 2026-11-30.** The built sheet is direction 2, the effort meter (§14.2, §14.8). The meter's rules are in `DESIGN.md`. The text below describes the first list sheet, kept for history.

Plan step R3 applies these word for word.

1. **Components → Modal.** After `` `SleepEditSheet` (EDIT SLEEP task sheet) `` add `` `EffortRatingSheet` (HOW HARD IT FELT task sheet) ``.
2. **Form rows and pickers → Task controls.** After the `GoopChoiceRow` sentence ending "Unselected rows have a `contributorBorder` hairline." add:

   > A choice between numbers, such as the effort rating, puts the number in the symbol slot in Sofia `valueRow`, `textSoft`, or `strainLight` when selected, with the number's word as the title.

No rule changes. The rating uses a task sheet, choice rows, a `GoopRow` that opens a sheet and the existing pending states.

## 7. Fixtures

- **Book** `fixtures/v2/edits/book_rated.json`: `book_edited.json` plus `ratings: [{id: "7300000000000000101", rpe: 7, updated_at: "2026-03-12T09:00:00Z"}]` (the edited Boxing on 2026-03-10).
- **Golden** `fixtures/v2/edits/snapshot_rated.json`: `snapshot` over `store_edit` with that book. Boxing 101 has `rpe: 7`; every other workout has `rpe: null`.
- **Every golden** with a workout object gains `"rpe": null`; every golden with `edit_limits` gains `"rpe_scale": "cr10"`. No value changes, and `score_version` stays.
- **Requests.** `fixtures/v2/edits/requests/rate.json` is `{"rpe": 7}`. The refused rows of §4.4 are table tests in Go (`internal/activities`, `internal/serve`), because some of them, such as a body that isn't JSON, can't be stored as JSON files.
- **App.** The edit fixture takes two more keys (built in R3 in place of a separate launch argument): `-GHealthFixture edit -GHealthEditFixture rated` loads `snapshot_rated` and opens Boxing `7300000000000000101`; `ask` opens Kickboxing `7300000000000000102` (2026-03-10, unrated) and opens the sheet as after END. Waiting and refusal use `-GHealthMutationMode offline` and `reject-400`. Seeded `-GHealthLiveFixture ended_*` sessions don't ask: only a real END does.

Every value is synthetic.

## 8. Tests

The plan lists each with its step. In summary:

- **Go.** Every row of §4.4; replay without a write; DELETE and 404; transport (405 with `Allow`, query, trailing slash); horizon; a hidden entry's rating is kept and not shown; permanent delete removes a ghoops rating; retention; `save` keeps `ratings`; CLI and HTTP give the same body; the goldens.
- **GHealthCore.** `EffortScale` words and values; decoding against an older Mac (`rpe` and `rpe_scale` nil); the `rate` change: patch, lock, settle, both rollback sentences.
- **UI.** The row's four states; the sheet; asking after END and after ADD, and not after a relaunch; waiting and refusal; AX5. The full suite passes with its one skip by design.

## 9. Later: checking Strain against the ratings

Not built in this plan's first five steps. Step R6 builds it once the owner has rated at least 14 sessions in one category, the number the research gives for detecting r 0.7.

**`ghoops strain check [--days N]`** (default 180, at most 400), `kind: "strain_check"`. It reads `workouts` over the range and prints counts and coefficients only, never a session, a time or a value:

| Field | Meaning |
| --- | --- |
| `categories` | For `combat`, `strength`, `walking`, `cardio`, `other`: `{rated, needed_r07: 14, needed_r05: 30, rho_load, rho_intensity}` |
| `rho_load` | Spearman's ρ of `rpe × active minutes` against `trimp`, 2 dp; null under 5 rated sessions |
| `rho_intensity` | Spearman's ρ of `rpe` against `trimp / active minutes`, 2 dp; null under 5 |
| `walks_rated_3_plus_strain_under_1` | A count. Walks the owner rated 3 or more that scored under 1 Strain: the floor cliff of #29 on real sessions. |

- **Why both.** `rpe × minutes` and TRIMP both grow with duration, so `rho_load` is partly minutes against minutes. `rho_intensity` removes that (research §7, "Two traps").
- **What it can't show.** Neither number tests `StrainK` or `StrainTrimpCap`, because any increasing map keeps the same order (research §7).
- **What a gap leads to.** A low `rho_intensity` for `strength` with high ratings would show the resistance gap of research §4 on the owner's own data. The answer would be a separate spec, for example a strength add-on. The research recommends none until the data shows the gap. For walking: on 2026-11-22 the lead kept the floor's cliff (#29) and will review it if the ratings show walks ranked wrongly against how they felt. Walking's `rho_intensity` and the count above are that evidence.
- **Who runs it.** The lead, as a counts-only read under AGENTS.md. Its output carries counts and coefficients only, so it can be recorded in `acceptance.md`.

The 14 and 30 are the research's power numbers (80% power, two-sided 5%), not engine numbers; they appear only in this CLI body.

## 10. Owner questions

1. **Approve the mockup** ([effort-rating.html](mockups/effort-rating.html)) before the flag goes live. The build runs dark until then. (2026-11-30: the owner turned down the built sheet. The question is now E1 in §14.8, against [effort-rating-v2.html](mockups/effort-rating-v2.html).)
2. **Agree to rate sessions.** The check needs about 14 rated sessions per category before it says anything.

## 11. Decisions for the lead

Each is written into the spec as recommended. **(lead?)** marks the ones to check.

1. **The workout page row replaces rows in the Edit and ADD sheets** (D5, D7). **(lead?)** The issue listed the Edit sheet and the ADD sheet. The alternative adds a `HOW HARD IT FELT` row to both, which needs the Mac to open either sheet and a second place for the value.
2. **Ask after ADD as well as after END** (D6). **(lead?)** Two sheets in a row after ADD (the ADD sheet, then the rating). The alternative asks after END only and leaves ADD to the row.
3. **A separate `ratings` array, not a field on the edit** (D4).
4. **Ratings follow the edit horizon** (D8).
5. **No remove button in the app** (D11).
6. **`rpe_scale` in `edit_limits`** as the sign that the Mac takes ratings (D9).
7. **The row sits above the zones** (§3.1), not with the notes at the bottom.

## 12. Open questions

1. **Asking 30 minutes later**, as Foster does, would need a notification. Not built; the rating can be changed for 30 days.
2. **Band-recorded sessions are never asked** (§3.3). If the owner mostly records boxing on the band, few sessions get rated. A counts-only read of `rpe` against `kind` after two weeks shows whether that happens.

## 13. Lead review (2026-11-22)

The lead approved the spec at `1d703fe` and accepted both §11 calls marked **(lead?)**: the `HOW HARD IT FELT` row on the workout page instead of rows in the Edit and ADD sheets, and one ask after ADD as well as after END. Build R1 to R4 dark, one commit each. R5 waits for the owner's approval of the mockup; R6 waits for the rated sessions. Neither is built tonight.

## 14. A quicker sheet (2026-11-30)

Design delegate, 2026-11-30, against `main` at `f54e804`. Mockup: [mockups/effort-rating-v2.html](mockups/effort-rating-v2.html). Renders in `mockups/screens/`:
- `effort-rating-v2-glance.png`: the four directions side by side, as each opens and at the tap. Start here.
- `effort-rating-v2-grid.png`, `-meter.png`, `-words.png` and `-inline.png`: one direction each, showing the ask, the tap, the row after saving and one more state.
- `effort-rating-v2-classic.png`: all four on Classic.

The Night ridge ground is the app's own echo. `NightRidgeArt`, `GoopArtworkBlur` and `GoopEcho.make` drew it on the Mac from a synthetic night, compiled in a throwaway SwiftPM package (peak luminance 0.0338). The page behind the sheet copies `screenshots/background-inner/ridge-workout.png`. Every value is synthetic.

### 14.0 In plain words

- **The problem.** The owner's verdict on the built sheet was "This UI sux." Eleven rows and a SAVE RATING button fill the screen, read like a settings page and take two taps. The owner skipped WHOOP's long Journal lists for the same reason.
- **Four directions.** Each saves in one tap or one slide and fits in under half the screen: 1, tap a number; 2, slide a meter; 3, five words; 4, rate on the page with no sheet.
- **Recommendation: 1, tap a number.** A short sheet with the eleven numbers in two rows. Touch one and its word shows; lift and it saves.
- **What stays.** Foster's 0 to 10 and its words. The ask comes once, after END and after ADD. × skips, and nothing reminds. No score uses the rating. HOW HARD IT FELT on the workout page changes it later.
- **Readability.** Every text, number and selection mark passes the §2 rule of [background-spec.md](background-spec.md) in all 32 frames, on the echo and on Classic.

### 14.1 What others do

| App | How you rate | Taps | Lesson |
| --- | --- | --- | --- |
| **Apple Watch** [apple-end] | At End: "Turn the Digital Crown to indicate your effort, then tap Done." On iPhone: "tap Effort, drag the slider to change your rating, then tap Update." Bands 1–3 easy, 4–6 moderate, 7–8 hard, 9–10 all out [groovy]. | Crown, then Done; three on iPhone | Apple pre-fills its own estimate. DC Rainmaker found "in almost every workout, it rates it a '7'" [dcr]. |
| **Garmin** [garmin-fr45] | When you save: perceived effort, then how you felt. Set to "Workouts Only" or "Always". | Two questions | One user's answer to "does anyone bother entering these ratings?" was "I just smashed in very light and neutral mood every time" [reddit]. |
| **Strava** [strava] | "How did that activity feel?" on the save and edit screen; a slider on the web. 1 to 10, "Easy" to "Max Effort". | One question | It feeds Relative Effort when heart rate is missing. |
| **WHOOP** | Doesn't ask (§2). | — | — |
| **0 to 10 surveys** (Net Promoter) [nps] | All eleven numbers on screen, "without scrolling sideways", buttons "easy to tap". | One | Two rows do this on a phone. |

**Borrowed:** Apple's moment and its way back, Strava's single question, and the surveys' whole scale on screen. **Left out:** a pre-filled estimate, Garmin's second question, a separate Save step, and colour per number (§14.3). A pre-fill is a guess from heart rate, so it would pull the rating toward the thing §9 checks it against.

### 14.2 The four directions

| | How you rate | Taps | Sheet height (874 pt screen) | Foster's words | New in DESIGN.md |
| --- | --- | --- | --- | --- | --- |
| **1 · Tap a number** ★ | Eleven tiles in two rows. Touch one: its word shows above. Lift: it saves and the sheet closes. | 1 | 311 pt, 36%; 434 pt, 50% at AX5 | While touching, and on the row after | A sheet with no commit that fits its content |
| **2 · Slide the meter** | A big number and word over an 11-step meter. Slide anywhere on it; let go to save. | 1 slide | 323 pt, 37% | As you slide | As 1, plus a scrubbed control: an exception to "no sliders" |
| **3 · Five words** | Five tiles: Easy 2, Moderate 3, Hard 5, Very hard 7, Maximal 10. OTHER NUMBERS opens 1's grid. | 1; 2 for 0, 1, 4, 6, 8, 9 | 335 pt, 38% | Always, for those five | As 1 |
| **4 · Rate on the page** | No sheet. A card holding 1's grid takes the row's place on the workout page; a tap folds it into the row. | 1 | No sheet; the card is 194 pt | While touching | A task card on a page; it changes D6 |

All four keep the sheet chrome of a `GoopTaskSheet` (grabber, 50 pt header, centred `labelNav` title, × on the right, the echo on art and `Goop.Gradient.sheet` on Classic), the footnote `Your rating stays on your Mac. It doesn't change Strain.` in `bodySmall` `text2`, and the ids `rating-sheet`, `rating-close`, `rating-0` … `rating-10` and `rating-error`. None has `rating-save`. Every one shows the built row afterwards: `HOW HARD IT FELT`, `7 · Very hard`, chevron (§3.1, unchanged).

**1 · Tap a number** (positions from the sheet's top edge):
- **Readout**, centred 80 down. Empty: `How hard was the whole session?` in `bodyMid` `legendText`. While a finger is down, or when a rating is stored, the number in Sofia `valueStat` (34) white, then Foster's word in `labelWorkoutTitle` white, 10 apart on one baseline. 6, 8 and 9 show the number alone. VoiceOver skips the readout, because the tiles say the same.
- **Grid**, 112 down, inside the 16 pt gutters. 0 to 5 are six tiles 55 × 56 pt, 8 apart; 6 to 10 are five tiles 67.6 × 56, 8 apart; the rows are 8 apart. Radius 12 (`radiusChoice`). The number is Sofia `valueRow` in `textSoft`, centred.
- **Tile ground.** A `cardRaise` lift on art (`controlFill` on Classic). A second `cardRaise` rises from the bottom: empty at 0, half the tile at 5, full at 10.
- **The chosen tile** is the choice selection alone, as on a chosen `GoopChoiceRow`: `strain` at 13%, a 1.5 pt `strain` stroke and the number in `strainLight`. It has no lifts, so the stroke keeps 3:1 against the fill.
- **Footnote** 256 down. The sheet ends 34 pt below it plus the home-indicator inset: 311 pt.
- **Touch.** Touch-down chooses the tile under the finger and shows its word, with a selection haptic. Sliding onto another tile moves the choice, with a haptic at each change. Lifting on a tile saves it with a success haptic, and the sheet closes 0.25 s later so the choice is seen. Lifting outside the grid puts the readout back and saves nothing. Lifting on the stored number closes the sheet and sends nothing. × and a swipe down skip, as now.
- **Dynamic Type.** Numbers cap at 1.35×. At accessibility sizes the grid goes four across (4, 4 and 3) with 56 pt tiles, and the prompt and footnote wrap. At AX5 that's 434 pt, half the screen. If the fitted height would pass half the screen (a smaller phone), the sheet uses the large detent and scrolls.
- **VoiceOver.** Eleven buttons labelled by `EffortScale.spoken` ("7, very hard"); the stored one has the selected trait. Double-tap saves and closes; the row then reads the new value.

**2 · Slide the meter:**
- The number is Sofia `scoreLive` (68, fixed size), centred 98 down: `—` in `text2` until touched. Foster's word in `labelWorkoutTitle` sits 146 down; the prompt takes its place until touched.
- The meter is eleven bars, 30 pt wide and 4 apart, rising from 14 to 54 pt, bottoms at 226 down, radius 4 (`radiusSegment`). Lit bars are `strain`. Unlit bars are white 12% (`rangeSelectedOnArt`) on art and `segmentOff` on Classic. The step numbers under them are Sofia `axis` (11) in `iconMuted`, and the current one is white.
- Touching anywhere in the full-width band sets the value under the finger. Sliding changes it, with a haptic per step. Letting go saves and closes. If the finger travels more than 44 pt vertically, the gesture cancels, so a swipe down to dismiss never saves.
- VoiceOver gets one adjustable element ("How hard it felt, 7, very hard"). Swipe up or down changes it; double-tap saves.
- New: `GoopEffortMeter`, its gesture and haptics, and an exception to "Not in the system: toggles, steppers and sliders".

**3 · Five words:**
- Five tiles 67.6 × 104 pt, 92 down: the number in Sofia `valueStat` and the word in `labelMicro`, which wraps on its own (`VERY HARD` takes two lines). Same grounds and selection as 1.
- OTHER NUMBERS, 208 down, is a row on the `cardRaise` lift with the value `0, 1, 4, 6, 8, 9` and a push chevron. It opens a sub-step with `chevron.left` and 1's grid.

**4 · Rate on the page:**
- After END or ADD, the workout page opens with a 194 pt card where the row goes (radius 14, the page's card ground). The card holds `HOW HARD IT FELT` in `labelCard`, × on the right, the prompt, and 1's grid. The tiles are 50.3 and 62 × 52 pt, with `activityRow` as the base on Classic (The Lighter-Inside Rule).
- A tap saves and folds the card into the row (0.3 s; a cross-fade under Reduce Motion). ×, or leaving the page, folds it into the unrated `Rate` row. Tapping the row later opens the card again.
- `ratingPrompt` opens the card instead of a sheet. Changing a rating later uses the same card, so the feature has no sheet.

### 14.3 Colour without judgement

Effort isn't good or bad, so no number gets its own hue.
- **No green, amber or red.** They are Recovery's band colours (The Score Owns Its Colour Rule). The zone colours are out too, because they mean heart-rate zones.
- **1, 3 and 4 show size with light.** Each tile's second lift rises from empty at 0 to full at 10. A higher number is a fuller tile, not a warmer one.
- **2 shows size with height and length.** Every lit bar is the same `strain`.
- **The only hue is `strain`**, the app's selection accent, on what you chose. Every choice in ghoops is marked the same way.

### 14.4 Recommendation: 1 · Tap a number

- **Fastest with nothing lost.** One tap reaches any of the eleven numbers. 3 is as fast for five of them only; its ratings would bunch on 2, 3, 5, 7 and 10, and ties weaken the ranks §9 compares.
- **It asks properly.** A sheet waits for a number or a ×, as Apple's End screen does. 4's card can be scrolled past, and §9 needs about 14 rated sessions per category.
- **It fits the system.** Tapping a choice applies it and closes the sheet, as the METRIC sheet does. It uses existing tokens and plain buttons. 2 needs ghoops's first slider-like control, a new gesture and an adjustable VoiceOver element. A tap on 2 also lands on a 30 pt step, so it leans on the readout.
- **Accessible by construction.** Eleven buttons, each at least 55 × 56 pt. It still fits half the screen at AX5.
- **Smallest change to what's built.** R3's sheet swaps its rows and commit for a grid. The row, the ask, the change queue and the Mac stay as they are.

Runner-up: 2, if the owner wants the most tactile version and accepts the bigger build and the rule exception.

### 14.5 Contrast

Measured as in [background-spec.md](background-spec.md) §15.4, on the drawn pixels of every frame: each item's colour against the brightest 1% of the ground under it, with a 2 pt margin. Text needs 4.5:1; numbers, icons and the selection marks 3:1. Worst item per direction:

| Direction · ground | Text (4.5) | Numbers, icons (3) | Selection mark (3) |
| --- | --- | --- | --- |
| 1 · Night ridge echo | 5.6 footnote (`text2`) | 5.0 chosen number (`strainLight`) | 3.4 chosen tile's stroke |
| 1 · Classic | 7.1 footnote | 5.4 × (`iconMuted`) | 4.3 chosen tile's stroke |
| 2 · Night ridge echo | 5.0 step numbers (`iconMuted`) | 5.8 empty `—` (`text2`) | 3.9 lit bar |
| 2 · Classic | 6.4 step numbers | 5.4 × | 5.1 lit bar |
| 3 · Night ridge echo | 5.6 footnote | 5.0 chosen number | 3.4 chosen tile's stroke |
| 3 · Classic | 7.1 footnote | 5.4 × | 4.0 chosen tile's stroke |
| 4 · Night ridge echo | 9.4 row value (`textSoft`) | 5.7 × | 4.6 chosen tile's stroke |
| 4 · Classic | 8.1 row value | 5.1 × | 3.8 chosen tile's stroke |

- **The chosen tile's stroke** is the closest item. A first draft kept the rising lift under the chosen tile, and the stroke fell to 2.5 to 2.7. Dropping the lifts from the chosen tile fixed it.
- **Faint by design.** The edges of the empty tiles and the unlit bars are 1.0 to 1.6:1 against the sheet, like every slab edge in ghoops. The number on each tile names the control, as the white label does on an outline button (background-spec §15.4).
- **Any scroll.** 4's card sits on the page, which scrolls over a still echo. The echo never passes 0.034, which keeps `text2` and `iconMuted` above 4.5:1 at any scroll position (background-spec §15.4).

### 14.6 What changes in the built R3 and R4 (direction 1)

R3 is built (`21c59b7`); R4 hasn't landed. Everything stays behind `GoopFeature.effortRating` until R5.

| Where | Change |
| --- | --- |
| `ios/GHealth/Edit/EffortRatingSheet.swift` | Replace the eleven `GoopChoiceRow`s and the `SAVE RATING` commit with the readout and the grid. A tap builds `ChangeBuilder.rate` and calls `model.submit`, as `save()` does now. The sheet closes 0.25 s after a successful submit. Tapping the stored number closes it with no change. If the phone can't write the change, the sheet stays open with the existing `rating-error` banner above the readout. |
| New `EffortScaleGrid` (in `ios/GHealth/Edit/`) | The tiles, the press-and-slide gesture, the haptics (`.sensoryFeedback(.selection)` on each change, `.success` on save), the reflow at accessibility sizes and the labels. |
| `GoopTaskSheet.swift` | A fitted detent for a sheet with no commit: the content's height plus the header and the bottom inset, or `.large` when that passes half the screen. The echo, grabber and × stay. |
| `GoopChoiceRow` | The number initializer from R3 has no caller left. Remove it and its gallery rows (E3). |
| `ComponentGallery` | The grid empty and with 7 chosen, at the default size and AX5, on Classic and on an art style. |
| `WorkoutScreen`, `AppModel.ratingPrompt`, GHealthCore, the Mac | No change. |
| UI tests | `testRatingSheet`: the row opens the sheet with `rating-7` selected; tapping `rating-5` closes it and the row reads `5 · Hard`; there is no `rating-save`. New: tapping the selected `rating-7` closes the sheet and queues no change. `testRatingAsk`, `testRatingAfterEnd` and `testRatingAfterAdd` stay. `testRatingWaitingAndRefused` taps a number instead of SAVE. `testAccessibilityTour` checks the sheet at AX5. |
| R4 (not landed) | The verify-ios feature file and `effort-rating-owner-test.md` describe tapping a number, with no SAVE. The acceptance screenshots are `rating-ask`, `rating-chosen` (the tap), `rating-rated` and `rating-ask-ax5`, next to this mockup's frames. |
| This spec | Once E1 is decided, §3.2 becomes §14.2's text for the chosen direction, and §6 becomes §14.7. |

Size: one commit plus docs, about the size of R3's sheet step. Directions 2 and 4 take about two commits each; 3 is 1's work plus the five tiles and a sub-step.

### 14.7 DESIGN.md changes (direction 1)

1. **Sheets and modals → Task sheet.** Add: "A one-tap choice, such as the effort rating, has no commit. Tapping a choice saves it and closes the sheet, as the METRIC sheet applies its choice. Its detent fits its content, and becomes large when that would pass half the screen."
2. **Form rows and pickers → Task controls.** Replace the sentence "A choice between numbers, such as the effort rating, puts the number in the symbol slot…" with: "A scale of numbers, such as the effort rating, is a grid of tiles with radius 12. Each tile has the number in Sofia `valueRow` `textSoft` on a `cardRaise` lift (`controlFill` on Classic; `activityRow` inside a card), and a second `cardRaise` that rises from empty at the lowest number to full at the highest. The chosen tile is the choice selection alone: a 13% `strain` fill, a 1.5 pt `strain` stroke and a `strainLight` number."
3. **Components → Controls.** Add `EffortScaleGrid`.

No new colour, type or radius tokens. Direction 2 would also add `GoopEffortMeter` and an exception to "Not in the system: toggles, steppers and sliders". Direction 4 would add a task card on a page to Sheets and modals.

### 14.8 What the owner decides

1. **E1. Which effort sheet?** 1, tap a number (recommended); 2, slide the meter; 3, five words; 4, rate on the page; or keep the built list.

Waiting for the lead once E1 is decided:
- **E2.** The DESIGN.md changes in §14.7 for the chosen direction.
- **E3.** Remove `GoopChoiceRow`'s number initializer (recommended), or keep it.
- **E4, only for 2.** Allow one scrubbed control, `GoopEffortMeter`.
- **E5, only for 4.** The ask becomes a card on the page, and D6 changes to match.


**Decided, 2026-11-30:**
- **E1 (owner): direction 2, slide the meter, with coloured bars.** The owner asked for coloured bars instead of a single blue.
- **Colour (lead).** The 11 bars use the heart-rate zone ramp, `zone1` → `zone2` → `zone3` → `zone4` → `zone5`, from the lowest step to the highest. Bars up to the chosen value are lit in their colour, and the rest stay unlit. Zone colours mean intensity, which is what effort is, and never good or bad. Recovery's green, yellow and red stay out. Each step's colour is a fixed design mapping of the 0–10 scale, not an engine number. Every lit bar and the selected step must still meet §2's 3:1 against the echo and Classic; if one falls short, it gets a thin outline.
- **E2 (lead): yes.** Apply §14.7's DESIGN.md changes, adapted to direction 2.
- **E3 (lead): yes.** Remove the choice row's number initializer, which no longer has a caller.
- **E4 (lead): yes.** Allow one scrubbed control, `GoopEffortMeter`, recorded in DESIGN.md as the only slider. A plain tap on a step also selects it and saves. Release always saves the value currently under the finger. VoiceOver uses adjustable actions.
- **Builder (owner, 2026-11-29): Opus at high effort.**
- **Step colours (lead, 2026-11-30):** the meter groups its 11 steps by Foster's words: `zone1` 0–1, `zone2` 2–3, `zone3` 4–5, `zone4` 6–8, `zone5` 9–10. This is the build's `GoopEffortMeter.stepColors`. The R5 approval record written by the builder is confirmed.

## Sources

§14's sources, retrieved 2026-11-30:

- **[apple-end]** Apple Support. "End and view a summary of your workout on Apple Watch", section "Rate your effort" (watchOS 26). https://support.apple.com/en-ge/guide/watch/apd95450de2a/26/watchos/26
- **[groovy]** groovyPost. "How to Track Your Training Load on Apple Watch". https://www.groovypost.com/howto/track-training-load-apple-watch/
- **[dcr]** DC Rainmaker. "Apple's New Training Load & Vitals App: After 30 Days of Usage". 2024-07-16. https://www.dcrainmaker.com/2024/07/apples-training-load-vitals-watchos11.html
- **[garmin-fr45]** Garmin. Forerunner 45/45 Plus Owner's Manual, "Enabling Self Evaluation". https://www8.garmin.com/manuals/webhelp/forerunner45/EN-US/GUID-2F32EAA2-ABC2-4D3A-8065-D5BC491160E0.html
- **[reddit]** r/Garmin. "Does anyone bother entering these ratings? And why are they only on some activities?" Search excerpt only; the page couldn't be fetched. https://www.reddit.com/r/Garmin/comments/1i27q6w/does_anyone_bother_entering_these_ratings_and_why/
- **[strava]** Strava Help Center. "Perceived Exertion". 2026-09-18. https://support.strava.com/en-us/articles/15401767-perceived-exertion
- **[nps]** SurveyVista. "NPS Survey Best Practices", rule 8 "Design for mobile". https://surveyvista.com/nps-survey-best-practices/

Retrieved 2026-11-22:

- **[garmin]** Garmin Support. "What Is the Self Evaluation Feature on My Garmin Watch?" https://support.garmin.com/en-US/?faq=8nISJXqSZVAI3Td4IWRqsA
- **[apple]** Apple Support. "Start a workout on Apple Watch", section "Rate your effort". https://support.apple.com/guide/watch/start-a-workout-apdd16e8761a/watchos
- **[sun]** Sun Apps. "Apple Watch Effort Score vs METs". https://www.sun-apps.com/en/blog/apple-watch-effort-score-vs-mets. Search excerpt only: "grouped as Easy, Moderate, Hard and All Out".
- **[whoop-rpe]** WHOOP. "Perceived vs Objective Strain: RPE vs WHOOP Strain." 2026-06-15. https://www.whoop.com/us/en/thelocker/perceived-vs-objective-strain-in-the-whoop-population/
- **[whoop-strain]** WHOOP. "How does WHOOP Strain work?" 2026-07-21 (research [S21]). https://www.whoop.com/us/en/thelocker/how-does-whoop-strain-work-101/
- **[haddad]** Haddad M, Stylianides G, Djaoui L, Dellal A, Chamari K. Session-RPE method for training load monitoring. *Front Neurosci* 2017, Table 1, the modified CR-10 scale by Foster et al. (2001) (research [S15]). https://pmc.ncbi.nlm.nih.gov/articles/PMC5673663/
- Research sources [S14], [S15], [S16] and [S18] in [strain-model-research.md](../v2/strain-model-research.md).
