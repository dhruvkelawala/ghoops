# ghoops: Journal redesign (Moons)

Status: design approved by the owner on 2026-12-07 in the Journal design thread. This spec is the hand-off; the lead assigns the build. Phone only. It changes [journal-spec.md](journal-spec.md) §8 and replaces [journal-hide-spec.md](journal-hide-spec.md). Where they disagree, this spec wins. §0 to §7 of journal-spec.md (the Mac, the bodies, the impact maths and its honesty rules) stand unchanged.

Mockups (rendered from the real SwiftUI on a Simulator over the fixture `fresh`, made-up journal numbers): [mockups/journal-redesign/](mockups/journal-redesign/).

| File | Shows |
| --- | --- |
| `home-ridge.png` | Home with the Journal button in place of the account button |
| `sheet-ridge.png` | The sheet on Night ridge, two habits tapped, three clear results |
| `sheet-contour.png` | The same on Strain contours: the tick colour follows the background |
| `sheet-empty.png` | A normal night: nothing tapped |
| `sheet-first.png` | The first day: no results yet |

## 1. What the owner said

On the shipped Journal (2026-12-07): "It's persistence and how much space it takes on homescreen. It also looks dumb and only has 3 options. I want better journal UX that's quick to go over and actually helps me with my habit tracking my health."

Through six rounds of mockups the owner decided:

| # | Decision | Owner's words |
| --- | --- | --- |
| D1 | **No Journal card on Home.** The top-left account button becomes a Journal button. More stays in the tab bar. | "put the tile / button at the top left in place of account because it anyways take us to more" |
| D2 | **A full-height sheet** opens from that button. | "full screen bottom sheet" |
| D3 | **Tap a habit to tick it, tap again to untick.** No commit button. | "I like the tapping UX where I just tap to tick it" |
| D4 | **A date with arrows** replaces the LAST NIGHT / TONIGHT switch. | "whoop does it by date and have arrows on either side to change date" |
| D5 | **The tick colour comes from the background,** measured from what sits behind the sheet. Not strain blue, not white, not the art's highlight colours. | "Instead of white, it should pick a color based on bg"; on the measured colour: "Yep. Way better." |
| D6 | **Moons:** each habit is a small disc that fills when tapped; results sit in one card below. | "Moons. But make sure all options are perfectly aligned." |

Rejected along the way: the shipped card (outline buttons), a slim Home row, a week dot-grid, a morning strip, per-habit Recovery rings and monitor-style tiles ("mid", "just looks ugly"), and a ledger list. A second opinion (Fable 5.2) pointed out why the rings and tiles failed: they put a statistic inside every toggle while most habits have none yet, so the screen fills with dashes and the tick is the quietest thing on it. Moons split logging from learning.

## 2. What other apps do

- WHOOP, Oura and Garmin log from a "+" or a prompt, not a card that's always on Home ([WHOOP Journal](https://support.whoop.com/s/article/WHOOP-Journal-Overview), [Oura tags](https://support.ouraring.com/hc/en-us/articles/360038676993-Using-Tags), [Garmin Lifestyle Logging](https://support.garmin.com/en-US/?faq=QKPwHY88Ug0tadEACs9Ul9)).
- WHOOP's Journal pages by date and suggests ten or fewer behaviours ([WHOOP Journal](https://www.whoop.com/us/en/thelocker/the-whoop-journal/)).
- Bearable ranks factors best to worst by effect, separately from logging ([Factor Effect Report](https://bearable.app/support/howto/the-factor-effect-report/)).

## 3. Home

- **The Journal button** replaces the account button in `GoopHomeHeader`, at the same place and hit area (44 pt tall).
  - A 32 pt circle filled `dateOuter` (the date capsule's fill), holding `GoopSymbol("book.closed", 14, text1, .medium)`.
  - VoiceOver: button `Journal`, identifier `journal-button`. Tap opens the sheet (§4).
  - The avatar fade behind it (`avatarGround`) stays.
- **It shows only when Journal exists:** `snapshot.journal` is present and at least one behaviour is enabled (today's rule for the card). Otherwise the account button shows as today, so an older Mac changes nothing.
- **The JOURNAL card leaves Home,** with its × and the `JOURNAL ON HOME` switch in More (journal-hide-spec). The stored keys `journal.home.enabled` and `journal.home.dismissedOn` are no longer read.

## 4. The Journal sheet

A `GoopSheet(title: "JOURNAL")`, `.large` detent, on the day's echo like every sheet.

### 4.1 Date

- `GoopDateControl`, centred, 2 pt below the title row. Its date is the journal date E (journal-spec §3).
- **Opening date:** last night (E = `default_date − 1`) before 12:00 London, today (E = `default_date`) from 12:00. This is `JournalText.homeDay`, renamed `openingDay`. It picks again each time the sheet opens.
- **Arrows:** right stops at E = `default_date` (shown as `TODAY`). Left stops at the earliest editable E: `default_date − horizon_days` from `status.edit_limits`, and no earlier than `snapshot.journal.from`. Without `edit_limits`, the left bound is `snapshot.journal.from`.
- Tapping the centre returns to `default_date`, as the control does on Home.
- **Status line** under the control, `bodySmall` `text2`, centred:
  - no taps for E: `Nothing tapped. A normal night.`;
  - n taps: `<n> tapped`;
  - while a journal change for E is unsettled, `SAVING` or `PENDING` follows after ` · `, in the existing `JournalSaveLabel` styles (journal-spec §8.5).

### 4.2 Moons

One disc per enabled behaviour, in catalogue order. Positions never move, so the same habit is always in the same place.

- **Grid:** 5 columns, 8 pt apart, 16 pt between rows, 16 pt below the status line. Column width = (content width − 32) / 5. A short last row keeps the same column width and is centred. Build it from rows of `HStack`, not `LazyVGrid`, so the centring holds.
- **Cell:** a 52 pt disc, 7 pt gap, then the Mac's name uppercased in `labelMicro`, centred, at most two lines, `minimumScaleFactor(0.85)`.
- **Alignment (owner, D6):** every label sits in a slot exactly two `labelMicro` lines tall, top-aligned, so every disc in a row shares one centre line whatever the label length. Size the slot from a hidden two-line `labelMicro` text so it follows Dynamic Type. The mockup was measured: every disc in a row has the same top and bottom to the pixel.
- **Off:** disc `dialWell` at 60% with a 1 pt `gridOnArt` stroke. Symbol 20 pt, light, `textSoft`. Label `textSoft`.
- **On:** disc filled with the echo accent (§5). Symbol `sheetFill`, medium weight. Label `text1`. No badge, halo or outline.
- **Symbols:** the journal-spec §8.2 map (`wineglass`, `cup.and.saucer`, `fork.knife`, `iphone`, `bolt.heart`, `thermometer.medium`, `airplane`, `flame`, `snowflake`, `pills`, `leaf`; any other key `circle`).
- **Tap:** the whole cell is the button. It flips at once, plays the selection haptic and saves through journal-spec §8.4 (whole-day PUT, no precondition, queued offline, `NOT SAVED` on Home after a refusal).
- **Motion:** while pressed, the disc scales to 0.94 (0.12 s ease-out). The fill crossfades in 0.15 s ease-out. Reduce Motion drops the scale and keeps the crossfade.
- **Not editable** (E + 1 outside the edit horizon, journal-spec §8.3): the grid at `Goop.Opacity.disabled`, ignoring taps. With the arrows bounded as §4.1 says, this happens only when `edit_limits` changes while the sheet is open.
- **VoiceOver:** each cell is a toggle named `<Name>, <EEE d MMM>` with the Mac's question as the hint and `.isSelected` when on. Identifier `journal-habit-<key>`.
- **Accessibility sizes:** one full-width row per habit, the disc at 36 pt to the left of the name, as today's buttons do.

### 4.3 What moves your Recovery

A `GoopCard`, 24 pt below the grid, titled `WHAT MOVES YOUR RECOVERY` (`labelCard`). It always describes today's impact, whatever date the arrows show (journal-spec §11 decision 8), and it shows only when `journal.impact` exists.

- **Result rows** (status `ok`), sorted by the size of the difference, largest first. Each row is 10 pt top and bottom, split by `GoopDivider(card: true)`:
  - the Mac's name in `bodyMid`;
  - under it, in `rowNote` `text2`: `<yes> yes · <no> no`;
  - at the right edge: the signed difference rounded to a whole number (`−9`, `+4`) in `valueMid`, then `GoopComparison(direction:metric: .recovery)`.
- **`No clear difference yet`** (one row, only if any habit is `unclear`): its note lists their names in catalogue order.
- **`Needs more nights`** (one row, only if any habit is `insufficient`): its note lists their names, then ` Needs <min_answers> of each.` when `score_constants.journal` is present.
- **VoiceOver on the two group rows** reads each habit with its counts, for example `No clear difference yet. Screen in bed, 22 yes, 30 no. Late caffeine, 13 yes, 39 no.`
- **Footnote:** `JournalText.impactFootnote(windowDays:)` as today. Without `score_constants.journal`, its first sentence is left out.
- **First day** (`started_on` null, or every habit `insufficient` with zero counts): the rows give way to one `bodyMid` `legendText` sentence, `Results appear once a habit has <min_answers> mornings after a tapped night and <min_answers> after an untapped one.`, then the footnote `Days you didn't tap count as no, from the first day you tap something. Your taps stay on <host>.` Without `min_answers`, the first sentence is `Results appear once a habit has enough mornings after tapped and untapped nights.`
- **While a journal change is unsettled,** `UPDATING` (`labelMicro` `text2`) sits at the right of the title and the rows keep the Mac's last values (journal-spec §8.5).
- **No engine number is typed into the app:** the minimum and window come from `score_constants.journal`, and the differences and counts from `journal.impact`. The goop lint's `enginenumber` rule must stay clean.

## 5. The echo accent

The tick colour is measured from the pixels behind the sheet (owner, D5).

- **Source:** the echo image the sheet sits on (`GoopEcho`, the 151 × 328 blurred copy of the Home art; background-spec §15). Average its RGB over the whole image in linear light.
- **Lift:** convert to HSL, keep the hue, set saturation to 0.85 and lightness to 0.72.
- **Grey backgrounds:** when the measured saturation is below 0.08 (the no-data echo, the grey stale echo), use `text1`. There is no hue to borrow.
- **Classic and Increase Contrast** have no echo. Measure the Classic sheet fill (`sheetFill`) the same way.
- **Contrast:** the accent must keep 3:1 against `sheetFill` and give the `sheetFill` symbol 3:1 on the disc. If it doesn't, raise the lightness in 0.02 steps up to 0.80.
- **Code:** a pure function in GHealthCore, `EchoAccent.color(average: RGB) -> RGB?` (nil for grey), with the app wrapping it in a `Color`. It is computed once per echo, when `GoopSceneStore` makes the echo, and passed through the environment as `goopAccent`.
- **Reference values** from the mockups:

  | Background | Measured average behind the sheet | Accent |
  | --- | --- | --- |
  | Night ridge | `#16132D` | `#897AF4` |
  | Aurora | `#0F0E23` | `#837AF4` |
  | Strain contours | `#0C1823` | `#7BBAF4` |

  Use these as GHealthCore test vectors with a tolerance of 2 per channel.

  Lead, 2026-12-08: the formula is the source of truth. The Strain contours accent was `#7ABDF4` in the mockup, which measured from an unrounded average. From the rounded `#0C1823` the formula gives `#7BBAF4`, which is the vector now. The two differ by 3 levels in one channel, which nobody can see.

## 6. Recovery detail

- The Journal section (the day card with habit buttons and `BehaviourImpactCard`) is replaced by one `GoopRow`: `JOURNAL`, with the note `<n> tapped the night before` or `Nothing tapped the night before`, `disclosure: .push`. Tapping it opens the sheet on E = selected date − 1.
- It shows under the same rule as today's section: Journal exists and E is inside `snapshot.journal`'s `from…to`.

## 7. What changes elsewhere

- **journal-spec.md:**
  - R4 (a card on Home) and R5 (the LAST NIGHT / TONIGHT switch) are replaced by D1 and D4;
  - §8.1 to §8.3 are replaced by §3, §4 and §6 here;
  - §8.4 to §8.6 stand;
  - add a pointer to this spec.
- **journal-hide-spec.md:** superseded. Remove the ×, the More switch and their tests.
- **DESIGN.md:**
  - Add **The Echo Accent Rule** (§5).
  - Amend "Strain Blue is the only interactive accent" to: "Strain blue is the interactive accent; on a sheet over the echo, a selection may use the echo accent instead (The Echo Accent Rule)."
  - Replace the `JournalHabitButton` entries under Buttons and Controls, and the Journal line under Components, with the moon toggle and the sheet.
  - Remove the Toggles line for `JOURNAL ON HOME`.
  - Remove "Only the activities entry pair and the Journal habit toggles share a row" from the Overview and the Entry-Pair Rule; the moon grid replaces the habit grid.
- **Mac:** nothing changes. No request, body, score or `schema_version`.

## 8. Fixtures and tests

- **Fixture sets:** `fresh`, `journal_first`, `journal_none` and `engine_none` stay. Add `journal_all`, a phone-side transform in `FixtureLoader` (as `journal_first` is). It enables all ten catalogue behaviours, marks the seven not in `fresh` as `insufficient` with small counts, and taps `alcohol` and `screen_in_bed` on `default_date − 1`. It drives the 10-moon layout.
- **GHealthCore:**
  - `EchoAccent` vectors (§5) and the grey cut-off;
  - `JournalText`: the status line for 0 and n taps, the result-row note, both group rows with and without `min_answers`, the first-day copy with and without constants, the opening day at 11:59 and 12:00 London.
- **UI:**
  - `testJournalSheetTap` (`fresh`): Home → `journal-button` → sheet opens on last night → tap `journal-habit-alcohol` → selected → tap again → not selected → right arrow → `TODAY`.
  - `testJournalMoonsAligned` (`journal_all`): every `journal-habit-*` frame in a row has the same minY and height.
  - `testJournalRecoveryRow` (`fresh`): Recovery → `JOURNAL` row → the sheet opens on the evening before.
  - `testJournalHidden` (`journal_none`): no `journal-button`; the account button shows; no Journal row on Recovery.
  - `testJournalFirstDay` (`journal_first`): the first-day sentence; with `engine_none`, the variant without numbers.
- **Captures:** `journal-moons-home`, `journal-moons-sheet` (`journal_all`), `journal-moons-empty`, `journal-moons-first`, `journal-moons-ax5` (accessibility size 5), on Night ridge and on Strain contours. Compare them with the mockups and write one line per capture: `match`, or the difference and its fix.
- **Removed:** `testJournalHomeTap`, `testJournalDismissForToday`, `testJournalDismissedYesterdayShows`, `testJournalHomeSwitch`, `testJournalHomeSwitchHiddenWithoutJournal`, and the old Recovery tap test.

## 9. Plan

Each step is green on trunk and pushed on its own. The redesign ships dark behind a new `GoopFeature.journalMoons` in `ios/GHealth/App/GoopFeature.swift` (the file was removed when the last flag went live, so JM2 recreates it): on in Debug, off in Release, until JM3. With the flag off, Release keeps today's Journal.

| Step | What | Done when |
| --- | --- | --- |
| JM1 | GHealthCore: `EchoAccent`, the `JournalText` copy of §4 and its tests. The `journal_all` transform and its decode test. | `make ios-core-test` passes. |
| JM2 | App, behind the flag: the Journal button, the sheet, moons, the results card, the echo accent through `GoopSceneStore`, the Recovery row. DESIGN.md changes of §7. | `make ios-test` passes with the one known skip; the §8 captures go to the lead with the comparison lines. |
| JM3 | Remove the flag and its file, the old card, the hide controls and their tests; update the `verify-ios` journal recipe. | `make ios-test` passes; Release build shows the Journal button. |
| JM4 | Lead with the owner: install to the phone with the next install. Owner check: open the sheet, tap and untap, change the date, see the tick take the background's colour. | Recorded in `acceptance.md`. |

## 10. Open questions for the lead

1. **Which habits are on.** The owner's complaint included "only has 3 options". The phone shows whatever the Mac enables, and changing that set is a Mac setting (`ghoops journal behaviours set`), which records `enabled_since` so newly enabled habits don't inherit weeks of silent "no". **Recommended:** at the JM4 install, ask the owner which of the ten to turn on, with all ten as the suggestion, and run the command with them present. Don't change the Mac's default set: a new default would have no `enabled_since` and would count past silence as "no".
2. **Counts for the grouped rows.** journal-spec §4 says the phone shows both counts on every row. Here the result rows do, but `No clear difference yet` and `Needs more nights` list names only. **Recommended:** accept. The counts matter where there is a number, and VoiceOver reads each habit's counts in the group rows.
3. **The account button.** It moves off Home; More is one tab away. **Recommended:** no replacement.

## Lead answers, 2026-12-08

1. **Which habits are on:** accepted as recommended. At the JM4 install, the lead asks the owner which of the ten habits to turn on, suggesting all ten, and runs `ghoops journal behaviours set` with the owner present. The Mac's default set stays as it is.
2. **Grouped rows show names only:** accepted. VoiceOver still reads each habit's counts.
3. **The account button:** accepted. No replacement.
4. **DESIGN.md:** the amendments in §7, including The Echo Accent Rule, are approved. JM2 makes them.
5. **Feature flag:** JM2 recreates `ios/GHealth/App/GoopFeature.swift` with `journalMoons` only, on in Debug and off in Release. JM3 deletes the file again.

The spec is ready to build: JM1 to JM3 go to Sol now.
