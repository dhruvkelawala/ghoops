# ghoops: hiding the Journal card on Home

**Superseded on 2026-12-07** by [journal-redesign-spec.md](journal-redesign-spec.md): the Home card is gone, so its × and the `JOURNAL ON HOME` switch go with it.

Status: written 2026-12-02 for the feature pass ([feature-pass-2026-12.md](feature-pass-2026-12.md) §1). It builds the owner decision in [journal-spec.md §11.1](journal-spec.md#111-owner-decision-2026-12-02-hiding-the-home-card). Where the two disagree, this spec wins for the hide controls. Phone only.

The owner said: "There should be a way to hide or dismiss the journal. I don't want to see it always." They chose two controls:

1. a × on the JOURNAL card that hides it for the rest of the day;
2. a `Journal on Home` switch in More, on by default.

## 1. What other apps do

| App | How a journal or prompt goes away |
| --- | --- |
| WHOOP | The Journal is switched on or off under More > App Settings > Journal ([WHOOP Journal Overview][whoop-journal]). Owners who never use the data switch it off altogether ([r/whoop][whoop-reddit]). |
| Oura | Tags are optional. Nothing on Today asks for them unless the member adds one ([journal-spec.md §1](journal-spec.md#1-what-other-apps-do)). |

ghoops keeps both routes: a quick × for one day and a switch for good. Neither touches the answers stored on the host.

## 2. Behaviour

### 2.1 Dismiss for today

- **Control:** an `xmark` `GoopSymbol`, size 13, in a 28 × 44 hit area: the same glyph and frame as the dismiss × on `GoopBanner` (`GoopControls.swift`). It sits at the far right of the card's title row, 8 pt after the `LAST NIGHT` / `TONIGHT` selector. Colour `textSoft`.
- **When the row doesn't fit:** if `JOURNAL`, the selector and the × don't fit on one line, as at accessibility sizes or on a narrow phone, the × stays on the `JOURNAL` line and the selector moves to its own line below it, left-aligned. Use `ViewThatFits`.
- **Tap:** the card leaves Home with the default removal transition (opacity; none when Reduce Motion is on). No banner and no undo. The card comes back on the next day, and the More switch is always there.
- **Which day:** the phone stores the `default_date` it showed when the owner tapped ×, as `journal.home.dismissedOn` (a `yyyy-MM-dd` string). The card is hidden while the current `default_date` equals that value. When `default_date` moves on, which happens when the host opens the next cycle at wake, the card comes back on LAST NIGHT, as §8.2 of journal-spec.md describes.
  - Why `default_date` and not midnight: a dismissal at 23:30 should still hold until the owner wakes up. The card is about cycles (LAST NIGHT is `default_date − 1`), so the cycle date is the day the owner means.
- **VoiceOver:** a button labelled `Hide Journal for today`, identifier `journal-dismiss`.
- **Pending taps:** dismissing never cancels a queued journal change. A refusal still shows Home's `NOT SAVED` banner naming `Journal, <EEE d MMM>`, as journal-spec.md §8.4 says.

### 2.2 `Journal on Home` switch

- **Where:** More, section `APPEARANCE`, after `MOTION`. The row is a `GoopRow` titled `JOURNAL ON HOME` holding a system `Toggle`, tinted `strain`, with no label of its own. The row's accessibility label is `Journal on Home`; its identifier is `journal-home-switch`.
- **Caption** under the row (the section's existing `caption` style): `Hides the Journal card on Home. You can still tap habits on Recovery.`
- **Default:** on. It is stored as `journal.home.enabled` (`Bool`).
- **Off:** Home shows no JOURNAL card, whatever the date.
- **On:** clears `journal.home.dismissedOn`, so the card shows straight away. Turning the switch on is a clear request to see the card.
- **Shown only when Journal exists:** the row appears only when `model.journal` is not nil (the host sends `snapshot.journal` and at least one behaviour is enabled). With an older host there is no card to hide, so there is no row.

### 2.3 What doesn't change

- The Journal section on Recovery detail (journal-spec.md §8.3) always shows, under the same rules as today. It is the way to tap habits while the card is hidden.
- The R1 rule stands: every untapped day after `started_on` counts as "no". Hiding the card is not "skip this day". The Recovery footnote already says "Anything you don't tap counts as no".
- Nothing goes to the host. No request, body, config key, score or `score_version` changes. `schema_version` stays 3.

### 2.4 Visibility rule

The JOURNAL card shows on Home when all of these hold:

1. the existing rule (journal-spec.md §8.1): Home shows today, `snapshot.journal` exists and at least one behaviour is enabled;
2. `journal.home.enabled` is true;
3. `journal.home.dismissedOn` is not the current `default_date`.

## 3. Storage

Both values live in the app's standard `UserDefaults` through `@AppStorage`, as `GoopHomeStyle.preference` already does. They are not in the App Group because widgets don't show the Journal. They survive app updates. Unpairing keeps them because they are about this phone, not about a host.

## 4. Code

- **GHealthCore:** `JournalHomeVisibility.shows(enabled: Bool, dismissedOn: String?, defaultDate: String) -> Bool`, plus the two key names as static constants. `JournalText` gains the caption and the VoiceOver label.
- **App:** `HomeScreen` reads both keys and applies §2.4 around `JournalCard`. `JournalCard` takes an optional `dismiss` closure and draws the ×. `GoopMoreScreen` adds the row of §2.2.
- **DESIGN.md:** today it says "Don't add settings switches on the phone. Settings live on the Mac" and "Toggles: settings live on the Mac, so the phone has no preference switches". Change both to say that settings for the score engine live on the host, and choices about this phone's display and notifications are a `GoopRow` holding a system `Toggle` tinted `strain` on More (this spec and [bedtime-reminder-spec.md](bedtime-reminder-spec.md)). Add the dismiss × to the `JournalCard` entry under Components. The first of the two builds to land makes the DESIGN.md change; the second only adds its row to the list.

## 5. Tests

- **GHealthCore** `JournalHomeVisibilityTests`: shown by default; hidden when `enabled` is false; hidden when `dismissedOn == defaultDate`; shown again when `defaultDate` is the next day; shown when `dismissedOn` is a malformed string.
- **UI** (`fresh` fixture set). UI tests set the two keys through UserDefaults launch arguments (`-journal.home.enabled NO`, `-journal.home.dismissedOn <date>`), which iOS reads natively, so no test hook goes into the app.
  - `testJournalDismissForToday`: Home → tap `journal-dismiss` → no `journal-card`; relaunch with the same fixture date → still hidden; Recovery still shows the Journal section.
  - `testJournalDismissedYesterdayShows`: launch with `dismissedOn` set to the day before the fixture's `default_date` → the card shows.
  - `testJournalHomeSwitch`: More → switch off → Home has no card → More → switch on → the card is back, even after a dismissal.
  - `testJournalHomeSwitchHiddenWithoutJournal` with `journal_none`: no `journal-home-switch` row.
- **Captures:** `journal-hide-home` (the title row with ×), `journal-hide-home-ax5` (accessibility size 5, selector on its own line) and `journal-hide-more`.

## 6. Plan

Each step is green on trunk and pushed on its own.

| Step | Who | What | Done when |
| --- | --- | --- | --- |
| JH1 | Opus (high) | GHealthCore `JournalHomeVisibility`, `JournalText` copy and their tests. | `make ios-core-test` passes. |
| JH2 | Opus (high) | The × on `JournalCard`, the More row, the Home rule, the DESIGN.md change of §4, the UI tests and captures. No flag: both controls only hide things, and with neither touched Home looks as it does today. | `make ios-test` passes with the one known skip; the three captures go to the lead. |
| JH3 | Lead with the owner | Install to the phone with the next phone install. Owner check: tap ×, see the card return next morning, switch it off in More. | Recorded in `acceptance.md`. |

## 7. Open questions for the lead

1. **Is the "day" for the × the cycle date (`default_date`) or the London calendar day?** journal-spec.md §11.1 says "until the next London day". **Recommended: `default_date`.** A dismissal late in the evening then lasts until the owner wakes up, instead of bringing the card back at midnight while they are still awake.
2. **Should the first dismissal explain the More switch?** For example, a one-time caption: "Hidden until tomorrow. Turn it off for good in More." **Recommended: no.** The owner chose both controls themselves, and the feature pass asks for less on Home, not more.
3. **APPEARANCE or a new HOME section in More?** **Recommended: APPEARANCE.** It is a display choice beside Background and Motion, and a one-row section adds weight.

[whoop-journal]: https://support.whoop.com/s/article/WHOOP-Journal-Overview
[whoop-reddit]: https://www.reddit.com/r/whoop/comments/wflagn/turning_off_journal/

## Lead answers, 2026-12-02

All three recommendations are accepted:

- "Today" is `default_date`.
- The first dismissal shows no hint.
- The switch goes under APPEARANCE.
