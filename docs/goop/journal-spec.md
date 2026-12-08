# ghoops: Journal

Status: approved by the lead on 2026-11-22 (spec commit `d0492fc`). Honest Display added the guardrails in §4 on 2026-11-26. **Redesigned with the owner on 2026-11-27** (§0.1): there are no morning questions now. The owner taps only what happened, and an untapped day counts as "no". **The owner approved [mockups/journal-taps.html](mockups/journal-taps.html) on 2026-11-27 and asked for the build**, which clears the J11 gate in the plan. Written for issue #3. See the [build plan](journal-plan.md) and [mockup](mockups/journal-taps.html).

**Phone redesign, 2026-12-07:** [journal-redesign-spec.md](journal-redesign-spec.md) replaces §8.1 to §8.3 (the Home card, the day switch, the habit buttons and the Recovery section) with a Journal button on Home and a sheet of moons. The Mac sections stand.

The owner tracks three habits the band can't see: alcohol, late caffeine and a late meal. On a normal day they do nothing. When one of those happens, they tap it on a card on Home, that evening or the next morning. The Mac stores the taps encrypted. Once a habit has enough mornings after "yes" and after "no", ghoops shows how Recovery after "yes" compares with Recovery after "no". It always calls this an association, never a cause.

## 0. Precedence and decisions

- This spec extends [spec.md](spec.md), [contract.md](../v2/contract.md), [scores.md](../v2/scores.md), [data.md](../v2/data.md) and [DESIGN.md](../../DESIGN.md). Where they disagree, this spec wins for the features described here.
- **It reopens Journal.** [spec.md §16](spec.md) put Journal out of scope. The owner listed #3 for the build on 2026-11-22, which brings it back in.
- **Two slices.**
  - Slice 1, logging: the Mac stores answers (CLI and HTTP), and the phone records taps.
  - Slice 2, the relation to Recovery: the Mac computes each habit's difference, and the phone shows it.
- **Owner decisions:**
  1. Journal answers and results stay on the Mac and the paired phone. They are left out of `brief`, `day`, `days` and every other body that agents read (§6.4). Confirmed by the owner on 2026-11-26.
  2. The 2026-11-27 decisions in §0.1.
  3. The owner approves [mockups/journal-taps.html](mockups/journal-taps.html) before the flag goes live. Until then the phone screens stay behind `GoopFeature.journal`, which is on in Debug and off in Release (§8.6).
- **Changes from the issue's sketch**, each explained in §11:
  - the habit list lives in the encrypted journal file, not in `config.json`;
  - `day.journal` becomes `snapshot.journal`, so the `day` body that agents read stays free of answers;
  - `brief` carries nothing from the journal, not even directions;
  - there is no `journal impact` command, because `journal show` carries the impact;
  - assistant changes are out of scope.
- **Mockup:** [mockups/journal-taps.html](mockups/journal-taps.html), one phone per key, rendered to `mockups/screens/journal-taps-<key>.png`:

  | Key | Screen |
  | --- | --- |
  | `home` | Home at 07:42: the JOURNAL card first under My Day, on LAST NIGHT, Alcohol tapped |
  | `tonight` | Home at 21:40: the card on TONIGHT, nothing tapped |
  | `waiting` | Home after a tap the Mac has not received yet |
  | `recovery` | Recovery detail for today: the buttons for the day before, then BEHAVIOUR IMPACT |

  The renders use synthetic values. Layout, colours, type, copy and icons must match; the habit symbols in the mockup are drawn stand-ins for the SF Symbols in §8.2. The first mockup, [mockups/journal.html](mockups/journal.html), shows the morning questionnaire that §0.1 replaces. Keep it for history, but don't build from it.

### 0.1 The 2026-11-27 redesign (owner)

The owner used WHOOP's Journal and dismissed it most days. In their words, the problem was "making decisions in the morning as soon as I wake up. Yes or no. It's boring and tedious." The grilling session settled these points:

| # | Decision | Why |
| --- | --- | --- |
| R1 | **No morning questions.** The owner taps a habit only when it happened. A day with no tap counts as "no" for every habit, from the day the journal started (§4). | On a normal day there's nothing to decide. If a tap is forgotten, a "yes" day is counted as "no". That pulls the difference toward zero; it can't invent a link. |
| R2 | **Three habits on by default:** Alcohol, Late caffeine, Late meal (§2). | The owner picked them. Each is something the band can't see, and the owner does each now and then. A habit needs at least `min_answers` mornings on each side within the window, so something done every day, or less than about weekly, never shows a result. |
| R3 | **Ask every day the same way.** ghoops doesn't prompt only on unusual mornings. | Oura's Smart Tags suggest tags when the score is higher or lower than usual ([Oura][o-smart]). Answers collected only on extreme mornings would skew the comparison. Under R1, a normal day already costs nothing. |
| R4 | **A JOURNAL card on Home** (§8.2), first under My Day. The same buttons sit on Recovery detail for the day before that Recovery (§8.3). | The owner checks Home every morning anyway. A Lock Screen widget would replace one of their current widgets and need its own path to the Mac. It's the first follow-up if taps get forgotten (§12). |
| R5 | **LAST NIGHT until 12:00, TONIGHT after.** A switch on the card changes the day. A second tap on a habit undoes it. | In the morning the owner means the evening before; in the evening they mean tonight. |
| R6 | **No "don't count this day" button.** | Kept simple. A night without the band has no Recovery, so it never counts anyway. |
| R7 | **No auto-fill.** | ghoops can't see drinks, caffeine or meals. Suggesting "feeling ill" from the Health Monitor was offered and left out. |
| R8 | **The YES/NO sheet and ANSWER JOURNAL go away.** | Tapping only what happened replaces them. |

## 1. What other apps do

| | WHOOP Journal | Oura tags | Garmin Lifestyle Logging | ghoops |
| --- | --- | --- | --- | --- |
| When | A morning prompt "about the day before", once sleep has processed ([WHOOP Journal][w-journal]) | Any time, for the current or a past day ([Oura, Using Tags][o-tags]) | Any time; optional morning or evening reminder ([DC Rainmaker][dcr-garmin]) | Any time, on Home or Recovery detail. No prompt. |
| Answer | Yes or no; some behaviours add a time or quantity | A tag is present or absent | Yes or no, with quantities | Tap what happened |
| A day with no answer | WHOOP tells members to "answer on the days you skip it too" ([WHOOP Journal][w-journal]) | No way to say "no": an untagged day looks the same as an unlogged one | Not complete until each behaviour is marked "no" ([DC Rainmaker][dcr-garmin]) | "No" from the journal's start (§4) |
| Repeats | Can copy previous answers, but not for logging during the day ([WHOOP Community][w-copy]) | none | none | Not needed: a normal day takes no tap |
| List | 300+ behaviours; WHOOP suggests "ten or fewer at a time" ([WHOOP Journal][w-journal]) | 100+ tags, plus custom ones | Built-in and custom behaviours | 11 built-in, 3 on by default (§2) |
| Result | At least the minimum "yes" and "no" answers within 90 days ([Behavior Insights][w-behaviour]) | Tags "don't directly change your daily scores" | Insights after weeks of logging | §4, with both counts on every row |

Other friction research behind §0.1:
- Daylio makes an entry "in two taps" ([Daylio][daylio]). CareClinic offers "Mark Same As Last" for symptoms ([CareClinic][careclinic]). Both cut each entry to a tap or two.
- Studies of experience-sampling apps find that people answer less often when they're asked more often ([Wen 2017][ema]).
- iPhone widgets and Lock Screen accessory widgets can carry buttons that run an App Intent without opening the app ([Apple][apple-interactive]). That makes a Lock Screen journal possible later (§12).

## 2. Behaviours

The Mac holds a fixed catalogue. Each behaviour has a key, a name and a question. The phone shows the Mac's name and keeps no copy of it. The question is kept for the CLI and for VoiceOver hints.

| Key | Name | Question | On by default |
| --- | --- | --- | --- |
| `alcohol` | Alcohol | Did you drink any alcohol? | yes |
| `late_caffeine` | Late caffeine | Any caffeine after 14:00? | yes |
| `late_meal` | Late meal | A large meal close to bedtime? | yes |
| `screen_in_bed` | Screen in bed | Used a phone or screen in bed? | no |
| `stress` | Stress | Did you feel stressed? | no |
| `sick` | Feeling ill | Did you feel ill or run down? | no |
| `travel` | Travel | Did you travel? | no |
| `sauna` | Sauna | Did you use a sauna? | no |
| `cold_exposure` | Cold exposure | An ice bath or a cold shower? | no |
| `melatonin` | Melatonin | Did you take melatonin? | no |
| `cannabis` | Cannabis | Did you use cannabis? | no |

- The owner chose the three defaults on 2026-11-27 (R2). `screen_in_bed` and `stress` were defaults before; they are now off.
- `cannabis` was added to the catalogue on 2026-12-08; the enabled-set limit stays at 1 to 10 keys (§5.4).
- The enabled set is always shown in catalogue order.
- Custom behaviours are out of scope. Adding one to the catalogue is a one-line Mac change.

## 3. Dates

- An answer belongs to a **journal date** E: the London date of the day it describes.
- It may affect the Recovery of cycle date **E + 1**, the morning after. Recovery for date D comes from the night ending on D (scores.md §2.1).
- **Allowed dates:** `default_date − horizon_days ≤ E ≤ default_date`, where `horizon_days` is `status.edit_limits.horizon_days` (contract §5.11). This is the edit horizon applied to the Recovery date E + 1. E = `default_date` lets the owner tap tonight before the evening ends.
- Anything outside that range is `not_found`, the same as a sleep edit outside its horizon.
- **On Home**, LAST NIGHT is E = `default_date − 1` and TONIGHT is E = `default_date` (§8.2).
- **Start date.** The book's `started_on` is the first day whose silence counts as "no" (§4, §5.1). The first write that stores an entry sets it to the later of the written E and the London date of `now` minus one day. Later writes never move it, including edits to earlier dates. So the first tap, even a fix to an old day, can't turn weeks of untouched days into "no".

## 4. The relation to Recovery (slice 2)

Pure function in `internal/score`. For each enabled behaviour b, as of `default_date` D:

```
start_b = max(started_on, enabled_since[b])           # enabled_since[b] missing: started_on
window = Recovery dates R from D − (JournalWindowDays − 1) to D
for each R in window:
    E = R − 1
    v = Recovery(R).value                             # the reported integer, or null
    if the entry for E has an answer for b:   a = that answer
    else if started_on is set and E ≥ start_b: a = false   # silence is "no"
    else:                                     a = absent
    if a is present and v is not null: add v to yes (a true) or no (a false)
if either group has fewer than JournalMinAnswers values: status = "insufficient"
else:
    yes_mean = mean(yes), no_mean = mean(no)
    difference = yes_mean − no_mean
    se = sqrt(sample_variance(yes) / len(yes) + sample_variance(no) / len(no))
    if difference != 0 and abs(difference) ≥ JournalSEFactor × se:
        status = "ok"
        direction = "higher" if difference > 0 else "lower"
    else: status = "unclear", direction = null
```

- Constants are `JournalWindowDays = 90`, `JournalMinAnswers = 10` and `JournalSEFactor = 2.0` (Honest Display §7). Round both means, the difference and the standard error to 1 dp after deciding direction. These constants affect display only and carry no score version change.
- **They reach the phone** in `score_constants.journal` (§6.3). The phone never copies them.
- **Recovery values:** the reported integer, so a reader can recompute the result from `days` rows (scores.md §1.1). A calibrating Recovery with a value counts. A null Recovery does not count, and neither does that morning's answer, whether tapped or silent.
- **Silence (R1).** Untapped days count as "no" from `start_b`. An explicit `false` stored by the CLI counts as "no" as before. Before `start_b`, only stored answers count.
- **Honesty rules:**
  - Both sides must reach the minimum to report the means, difference and standard error.
  - Both counts are always reported, and the phone shows them on every row.
  - The copy says "associated with" and never "causes", "improves" or "hurts".
  - The footnote says that untapped days count as no, and that fewer mornings make the difference less certain.

## 5. Mac: store and CLI (slice 1)

### 5.1 Store

- **File:** `<state dir>/journal-v2.enc`, beside `activities-v2.enc`. It uses the same AES-256-GCM envelope (header `ghealth-cache-v2\n`, the header and service as additional data) and the same Keychain key.
- **Plaintext inside the envelope:**

  ```json
  { "version": 1,
    "behaviours": null,
    "started_on": "2026-02-08",
    "enabled_since": {},
    "entries": [ { "date": "2026-03-09", "answers": { "alcohol": true }, "updated_at": "2026-03-10T07:42:00Z" } ] }
  ```

  - `behaviours` null means the defaults. `answers` maps catalogue keys to booleans. A key with no answer is absent.
  - `started_on` (Date or null) and `enabled_since` (key → Date) are new on 2026-11-27. They are additive, and `version` stays 1. The J1 reader ignores unknown fields, so a rollback still reads the file.
  - A book with entries but no `started_on` (written before 2026-11-27) reads as `started_on` = its earliest entry date. The next write stores that.
- **`started_on`** follows §3.
- **`enabled_since`** records, for each key that `journal behaviours set` or `reset` turns on and that was off before, the London date of `now` minus one day. Keys enabled by default have no record and start at `started_on`.
- **Writes:** atomic rename under its own advisory lock, `journal.lock`. The collector and the activity routes never touch this file.
- **Retention:** every write drops entries whose date is more than 400 days before the London date of `now`.
- **Missing file:** the defaults, `started_on` null and no entries.
- **Unknown keys:** answers for a key that is no longer enabled stay stored and are ignored, so turning a behaviour back on restores its history.
- **The server** reloads the file when its modification time or size changes, as it does for activities (contract §7.4).
- **No behaviour key or answer appears in plaintext** on disk, in logs or in error messages.

### 5.2 `ghoops journal show [--days N]`

Prints the `journal` body (§6.1). N is 1 to 90, default 30; the range ends at `default_date`.

### 5.3 `ghoops journal set [--date D] KEY=yes|no|clear …`

- Reads the stored entry for D, applies each argument, and stores the result. `clear` removes that answer. An entry left with no answers is removed.
- `--date` defaults to `default_date − 1`, the evening before today's Recovery.
- Validation matches the PUT (§6.2): a key outside the catalogue, a value other than `yes`, `no` or `clear`, or no `KEY=` argument at all is usage exit 2 with `Invalid journal field: answers.`. A date outside §3 is exit 2 `not_found`.
- After `started_on`, `no` and `clear` count the same in §4. Both stay, for days before the start.
- Prints the `journal_entry` body. It sends no precondition.

### 5.4 `ghoops journal behaviours [set KEY[,KEY…] | reset]`

- Without a subcommand, prints `journal_behaviours`: every catalogue behaviour in order as `{key, name, question, enabled, default}`.
- `set` replaces the enabled set: 1 to 10 distinct catalogue keys, otherwise exit 2 with `Invalid journal field: behaviours.`. It records `enabled_since` for newly enabled keys (§5.1).
- `reset` stores null, which means the defaults, and records `enabled_since` in the same way.
- This is a Mac setting, so there is no HTTP route for it (DESIGN.md: settings live on the Mac).

## 6. Mac: HTTP and bodies (schema 2, additive)

### 6.1 `GET /v2/journal` and the `journal` body

Query: `days` (optional, 1 to 90, default 30). Any other parameter is `invalid_request`.

| Field | Type | Rule |
| --- | --- | --- |
| envelope | | contract §5.1, `kind: "journal"`, with `score_version` and without `score_config` |
| `default_date` | Date | |
| `from`, `to` | Date | `to = default_date`, `from = to − (days − 1)` |
| `started_on` | Date? | §3, null before the first entry. New on 2026-11-27. |
| `behaviours` | array | the enabled set in catalogue order, each `{key, name, question}` |
| `entries` | array | stored entries with `from ≤ date ≤ to`, ascending, each `{date, answers, updated_at}`. Dates with no entry are absent. |
| `impact` | object | slice 2 (§6.3). Absent from a slice-1 Mac. |

`ghoops journal show` prints the byte-identical body (contract §1.1).

### 6.2 `PUT /v2/journal/<date>`

```json
{ "answers": { "alcohol": true } }
```

- **Transport:** bearer authentication, `application/json`, at most 64 KiB, no query string. Any other method on this path is `method_not_allowed` with `Allow: PUT`. `/v2/journal/` is `not_found`.
- **Replace:** the body's `answers` becomes the stored entry for the date. The phone therefore sends every answer it wants kept, including answers for behaviours it does not show (§8.4). `{}` removes the entry.
- **Lookup:** a malformed date or one outside §3 is 404 `not_found`.
- **Validation:** 400 `invalid_request` with `Invalid journal field: <field>.`:

  | Field | Fails when |
  | --- | --- |
  | `body` | not a JSON object |
  | `answers` | missing, not an object, a key outside the catalogue, or a value that is not `true` or `false` |
  | `if_updated_at` | present, non-null and not RFC 3339 |

- **Order of checks** under `journal.lock`, as for sleep edits (contract §7.2):
  1. Validate.
  2. If the answers equal the stored ones, answer 200 with the stored entry. A replay after a lost answer never trips the check.
  3. Otherwise, if `if_updated_at` is present and does not match, answer 409 `conflict` with `This day's journal changed on your Mac.`. Null means "I expect no entry"; a time must equal the stored `updated_at` truncated to the second. **The phone leaves the field out** (§8.4, §11 decision 10).
  4. Otherwise store the answers with `updated_at = now`, and set `started_on` if it is null (§3).
- **Response 200:** the envelope with `kind: "journal_entry"`, `date`, and `entry: {date, answers, updated_at}`, or `entry: null` after `{}`.
- **No DELETE route.** `{}` does the same job.

### 6.3 Slice 2 additions

- `journal.impact`:

  | Field | Type | Rule |
  | --- | --- | --- |
  | `from`, `to` | Date | the Recovery dates of §4's window |
  | `behaviours` | array | one per enabled behaviour, in `behaviours` order |
  | `….key` | string | |
  | `….status` | string | `ok`, `unclear` or `insufficient` |
  | `….yes_mornings`, `….no_mornings` | int | the counts of §4, silent days included, always present |
  | `….yes_mean`, `….no_mean` | `num?` | 1 dp, null when `insufficient` |
  | `….difference`, `….se` | `num?` | Difference and standard error, 1 dp, null when `insufficient` |
  | `….direction` | string? | `higher` or `lower` when `ok`, otherwise null |

- `score_constants.journal` = `{window_days: int, min_answers: int, se_factor: num}` on bodies that carry score constants (contract §5.1.1). A client treats fields omitted by older Macs as unknown.

### 6.4 Where answers appear, and where they never do

- **They appear** only in `journal` and `journal_entry` bodies and in `snapshot.journal`. `snapshot.journal` equals `ghoops journal show` (default `days`) with the same `now`.
- **They never appear** in `day`, `days`, `sleep`, `workouts`, `status`, `heart_rate` or `brief`. `brief` gains nothing, not even directions, in any mode (owner, 2026-11-26).
- **Agent rule,** added to contract §9: agents must not read `journal`, `journal_entry` or `snapshot.journal`, or pass them to a model. Assistant setups outside this repo are not changed.
- **Older Macs:** a Mac without this feature omits `snapshot.journal` and answers `not_found` on the journal routes. The phone then hides every journal surface.

### 6.5 Contract bookkeeping

- Envelope `kind` list (§5.1): add `journal`, `journal_entry` and `journal_behaviours`.
- Methods (§7.1): add `PUT /v2/journal/<date>`. Request bodies: add the journal PUT.
- CLI table (§3): add the three commands.
- `status.edit_limits.horizon_days` (§5.11): add "It also bounds journal dates (journal-spec §3)."
- Errors (§6): add the journal messages.
- data.md: add the `journal-v2.enc` paragraph after the activities one, with `started_on` and `enabled_since`.
- scores.md Journal section: the silence rule of §4.

## 7. Fixtures (Go)

- **`fixtures/v2/journal/book_basic.json`:** a plaintext journal book for tests, `"synthetic_fixture": true`. It holds the three defaults, `started_on` 2026-02-08, and sparse entries (taps only) from 2026-02-08 to 2026-03-09. Over `store_full` at the reference `now`:
  - one behaviour is `ok` and `lower`;
  - one is `unclear`;
  - one is `insufficient` with 4 "yes" mornings;
  - silent days count as "no" from `started_on`, and the counts show it.
- **`fixtures/v2/journal/book_enabled_since.json`:** `sauna` enabled after `started_on`, so its "no" days start later than the others'.
- **Goldens:** `journal/journal_basic.json` (`journal show`) and `journal/journal_empty.json` (no file, `started_on` null). Both carry `impact` and `started_on`.
- **Shared vectors:** `fixtures/v2/scores/journal.json` covers minimum counts, the standard-error boundary, equal samples, rounding, silent days before and after `start_b`, a null Recovery on a silent day, and an explicit `false`.
- **Requests:** `fixtures/v2/journal/requests/*.json`, each with the body, the expected status and the field or message. They cover every row of §6.2, the horizon edges, the precondition, replay, `{}`, and the first write that sets `started_on`.
- **Preview:** `scripts/goop_preview_fixtures.py` `add_journal` writes `snapshot.journal` (with `started_on` and `impact`) into `preview/snapshot_fresh.json` and `snapshot_stale.json` from `journal_basic.json`, re-dated to the preview `default_date`, and adds `score_constants.journal`.

## 8. Phone

### 8.1 Where it shows

- **Home:** the JOURNAL card (§8.2), the first card under My Day, above TODAY'S ACTIVITIES, with Home's usual 12 between cards. It shows only when Home shows today.
- **Recovery detail:** the Journal section (§8.3) below the insight card and the CALIBRATING card, above Weekly Trends.
- Every journal surface shows only when `GoopFeature.journal` is on, `snapshot.journal` exists and at least one behaviour is enabled.

### 8.2 The JOURNAL card on Home (mockup `home`, `tonight`, `waiting`)

A `GoopCard`:

1. **Title row:**
   - Left: `JOURNAL` in `labelCard` white. While a journal change for the shown date is unsettled, the pending label sits under it (§8.5).
   - Right: a `GoopRangeSelector` with `LAST NIGHT` and `TONIGHT`. Its segments grow to fit these labels (12 padding each side). The track, the 32 height and the selected fill stay as they are.
2. **Which day.** LAST NIGHT is E = `default_date − 1`, TONIGHT is E = `default_date` (§3).
   - The card opens on LAST NIGHT before 12:00 London time and on TONIGHT from 12:00. It picks again each time Home appears or the app comes to the foreground.
   - A choice the owner makes holds until the app leaves the foreground.
   - 12:00 is a display rule held in `JournalText`, like the 6-hour stale rule. It is not a score-engine number. If the goop lint's `enginenumber` rule flags it, allow-list that one line with a comment pointing here.
3. **Habit buttons,** 14 below the title row: one per enabled behaviour, in catalogue order.
   - Three per row, 8 apart, equal widths, at least 70 tall, radius 12 (`button`).
   - A part-filled last row keeps the same button width and starts at the left; its buttons never stretch to fill the row (owner, 2026-11-27). With all ten habits on, the card has four rows.
   - Each shows a 22 pt SF Symbol above the Mac's name, uppercased in `labelSmall`, centred, wrapping to at most two lines.
   - **Off** (no `true` answer for E): transparent, 1.5 pt `outlineBorder` stroke, symbol and label in `textSoft`.
   - **On** (`true`): 1.5 pt `strain` stroke, `strain` at 15% fill, symbol and label white.
   - At accessibility sizes, one button per row, with the symbol left of the label.
   - Symbols, keyed by behaviour (presentation only; names still come from the Mac): `alcohol` `wineglass`, `late_caffeine` `cup.and.saucer`, `late_meal` `fork.knife`, `screen_in_bed` `iphone`, `stress` `bolt.heart`, `sick` `thermometer.medium`, `travel` `airplane`, `sauna` `flame`, `cold_exposure` `snowflake`, `melatonin` `pills`, `cannabis` `leaf`; any other key `circle`.
   - VoiceOver: a toggle named `<Name>, <EEE d MMM>`, with the Mac's question as the hint.
4. **Tapping** flips the button at once and plays the selection haptic. Off → on stores `true`. On → off removes the answer. It saves through §8.4. There is no commit button.
5. **Footnote** (`GoopFootnote`), 12 below the buttons: `<EEE d MMM>. Tap only what happened. Anything you don't tap counts as no.`

### 8.3 The Journal section on Recovery detail (mockup `recovery`)

- A `heading` titled `Journal`, 30 above, as for Weekly Trends. Journal date E is the selected date minus one. If E is outside `snapshot.journal`'s `from…to`, the whole section is hidden.
- **The day card** (`GoopCard`):
  - Title row: the date as `MON 9 MAR` (`labelCard` white). The pending label sits at the right (§8.5).
  - The habit buttons of §8.2, for E.
  - The buttons respond only when E + 1 is editable: `EditLimits.editable(cycleDate: E + 1, …)`. Otherwise they show their state at `Goop.Opacity.disabled` and ignore taps. Without `edit_limits`, the bound is dropped and they always respond (edit-limits-spec).
  - Footnote: `The day before this Recovery. Anything you don't tap counts as no. Your taps stay on your Mac.`. When `started_on` is null or E is before it: `The day before this Recovery. This day counts only if you tap something. Your taps stay on your Mac.`
- **BEHAVIOUR IMPACT card** (slice 2), 12 below. It shows only when `journal.impact` exists and the selected date is `default_date`. Impact is computed as of today, so it never appears under a past Recovery.
  - Title `BEHAVIOUR IMPACT` (`labelCard`).
  - One row per behaviour, split by `GoopDivider`:
    - **ok:** the name in `labelCard`, with `<yes> yes · <no> no` beneath it in `rowNote` and `text2`. The signed difference uses Sofia `valueMid`, with a mint up triangle for higher and an amber down triangle for lower.
    - **unclear:** the note reads `No clear difference yet: <n_yes> mornings after yes, <n_no> after no.` and the value is `—` in `text2`.
    - **insufficient:** name, counts and `—` in `text2`. When `min_answers` is known, add `needs <min_answers> of each` to the counts.
  - A `GoopFootnote` at the bottom: `Average Recovery after yes minus after no, over the last 90 days. Days you didn't tap count as no. Associated with, not caused by. Fewer mornings make it less certain.`. "90" is `window_days`. Without `score_constants.journal`, the first sentence is left out.

### 8.4 Saving a tap

- Each tap goes to the existing `ChangeQueue` as kind `journal`, with request `putJournal(date, body)` and a `JournalPatch` applied over `snapshot.journal`.
- **Body:** every stored answer for E, including answers for behaviours the phone does not show, with pending patches for E on top, then the tapped key set to `true` (on) or removed (off). An empty result sends `{}`.
- **No precondition.** The phone leaves `if_updated_at` out, so the last tap wins. A new journal change for E replaces any journal change for E that hasn't been sent yet.
- **Offline:** queued, like activities and edits (§11 decision 4).
- **Refusal:** Home's existing `NOT SAVED` banner names `Journal, Mon 9 Mar`, and the buttons go back to the Mac's answers.

### 8.5 Pending states

They use the instant-saves vocabulary (DESIGN.md "Empty, loading and pending states"):
- The buttons show the phone's answers at once.
- The pending label is `SAVING` (`labelMicro` `text2`, after 0.6 s) or `PENDING` (`labelMicro` `caution`). There is no banner.
- While any journal change is unsettled, the impact card's title row shows `UPDATING` (`labelMicro` `text2`) and keeps the Mac's last values.

### 8.6 GHealthCore, flag and fixtures

- **Models:** `Journal` (gains `startedOn: String?`), `JournalBehaviour`, `JournalEntry` (answers `[String: Bool]`), `JournalImpact`, `Snapshot.journal`, `ScoreConstants.journal`.
- **Saving:** `JournalTap` replaces `JournalDraft`. Given the stored entry, the pending patches, a key and on/off, it gives the body of §8.4. `JournalPatch` and its `Overlay` support stay. `PendingChange.Kind.journal`, `Request.putJournal` and `EditAPI.putJournal(date:_:)` stay. The precondition goes.
- **Presentation:** `JournalText` gives:
  - the Home day choice (§8.2 item 2);
  - both day-card footnotes;
  - the Home footnote;
  - the impact notes and the impact footnote, from the Mac's numbers.

  `JournalText.answered` and the `NOT ANSWERED` copy go. The goop lint's `enginenumber` rule must stay clean.
- **Removed:** `JournalSheet`, the answers card, ANSWER JOURNAL and the journal waiting banner.
- **Flag:** `GoopFeature.journal` (`ios/GHealth/App/GoopFeature.swift`) stays on in Debug and off in Release until the owner approves the mockup and the turn-on step removes it.
- **Debug fixture sets:**
  - `fresh` carries `snapshot.journal` with `started_on`, taps and impact;
  - `journal_first` has `started_on` null, no entries, and every behaviour `insufficient` with zero counts;
  - `journal_none` removes `snapshot.journal`, as an older Mac does;
  - `engine_none` also removes `score_constants.journal`.

## 9. Tests

- **Go,** through the binary and HTTP:
  - `set` then `show` returns the same answers;
  - no behaviour key in plaintext in `journal-v2.enc`;
  - entries older than 400 days are dropped on write;
  - every request fixture;
  - the precondition, replay and `{}`;
  - the first write sets `started_on`, and an earlier-dated write later never moves it;
  - a pre-2026-11-27 book without `started_on` reads as its earliest entry;
  - `behaviours set` and `reset`, with `enabled_since` for newly enabled keys only;
  - `journal_basic` and `journal_empty` goldens;
  - `snapshot.journal` equals `journal show`;
  - `day`, `days` and `brief` bytes do not change when a journal file exists;
  - logs carry no body;
  - the §4 vectors, the impact goldens, `score_constants.journal`, and the timing check (§10).
- **GHealthCore:**
  - decoding `snapshot.journal` with and without `impact` and `started_on`;
  - `JournalTap` keeps hidden answers, removes a key on off, sends `{}` when empty, and sends no `if_updated_at`;
  - a second tap for E replaces the unsent first one;
  - `JournalPatch` over the snapshot;
  - the queue outcomes (accepted, waiting, refused) for `putJournal`;
  - `JournalText`: the day choice at 11:59 and 12:00 London, both footnotes, and the impact copy with and without `score_constants.journal`;
  - the §4 vectors decode.
- **UI:**
  - `testJournalHomeTap` with `fresh`: Home → tap ALCOHOL → the button is on → tap again → off; switch to the other day.
  - `testJournalRecoveryTap`: Recovery → tap a habit → Home shows the same answer for LAST NIGHT.
  - `testJournalHidden` with `journal_none`: no JOURNAL card on Home and no Journal section on Recovery.
  - Captures `journal-taps-home`, `journal-taps-tonight`, `journal-taps-waiting` and `journal-taps-recovery`, compared with the mockup.

## 10. Performance

Silent days now count, so impact needs a Recovery value for every R in the window with E ≥ the earliest `start_b`: up to 90 per snapshot. The builder computes only Recovery, not whole day rows. J5's "only dates with an entry" shortcut no longer holds. Acceptance: `GET /v2/snapshot` on `store_full` with a book started 90 days back is at most 20 ms slower than without a journal file, median of 20 runs (plan step J6).

## 11. Decisions made in this spec

1. **The list lives in `journal-v2.enc`, not in `config.json`.** `config.json` is plain JSON, and the list itself says something about the owner. Older binaries also reject unknown config keys (`DisallowUnknownFields`), so a rollback would break every route.
2. **`snapshot.journal`, not `day.journal`.** `day` and `days` are what agents read (contract §9.3). Keeping answers out of them keeps the owner's decision. A new snapshot key is additive and leaves every existing body byte-identical.
3. **One journal body, three kinds.** `journal show` carries the impact, so `journal impact` would only repeat it.
4. **Offline taps are queued, like activities and edits.** Since instant saves (2026-11-16), the lead's rule is to keep a change on the phone, retry it, and roll it back only when the Mac refuses it. A journal PUT replaces the whole day and is safe to replay.
5. **The edit horizon bounds journal dates.** No new limit is needed. The answers are booleans, so there is no length limit.
6. **WHOOP's rule with counts, made stricter by Honest Display.** Both counts show on every row; a difference needs 10 mornings on each side and twice its standard error.
7. **Silence is "no", from a start date (R1).** Oura's tags can't tell "no" from "forgot to log", so this spec first rejected presence-only logging. Silence from a known start date answers that objection. Every untapped day after `started_on` is a "no", and the copy says so on Home, on Recovery and under the impact. A forgotten tap can only shrink a difference. Days before the start still count only when tapped, so the first tap can't create weeks of "no".
8. **Impact only under today's Recovery.** It is computed as of today, so a past Recovery screen would show today's association under an old date.
9. **No new score version.** Impact changes no score.
10. **The phone sends no precondition.** Two quick taps on the same day would otherwise send a stale `if_updated_at` and be refused. Last tap wins. The CLI is the only other writer, and a lost race costs one boolean the owner can see and re-tap. The Mac keeps the check for any client that sends it.
11. **`started_on` and `enabled_since` are additive in version 1.** The J1 reader decodes into a struct without `DisallowUnknownFields` and checks only `version`. A version bump would make a rolled-back binary refuse the file.
12. **The range selector grows to fit its labels.** `GoopRangeSelector` is the app's only segmented control (DESIGN.md), so the day switch reuses it rather than adding a second one. Its 52-wide segments were sized for numbers and YES/NO.
13. **Habit buttons are a new control,** not chips: DESIGN.md says a chip is never tappable. They follow the outline button and use `strain` only as the selection accent. The build adds them to DESIGN.md's component inventory and to `ComponentGallery`.

### 11.1 Owner decision, 2026-12-02: hiding the Home card

From the feature pass, the owner said: "There should be a way to hide or dismiss the journal. I don't want to see it always." They chose both ways:

- **Dismiss for today.** A small × in the card's title row hides the JOURNAL card on Home until the next London day. The card comes back by itself.
- **Settings switch.** A `Journal on Home` switch in More, on by default. Off removes the card from Home until it is switched back on.

The lead settled these details:

- **Both are phone-only display choices, stored on the phone.** Nothing changes on the Mac, in the bodies or in the scores.
- **Only the Home card hides.** The Journal section on Recovery detail (§8.3) stays, so the owner can still tap there. For that reason the R1 rule (silence after `started_on` is "no") stays as it is. Hiding the card is not a "skip this day".
- **Dismissing doesn't touch answers.** The footnote's "Anything you don't tap counts as no" still holds for that day.

Build spec and plan: [journal-hide-spec.md](journal-hide-spec.md).

## 12. Out of scope

- Custom behaviours, quantities and times.
- Behaviour impact on Sleep or Strain.
- A morning notification or any notification permission (R3).
- Auto-filled answers (R7) and a "don't count this day" button (R6).
- **A Lock Screen widget with habit buttons:** the first follow-up if the owner finds taps get forgotten (R4). Lock Screen accessory widgets can carry buttons ([Apple][apple-interactive]). The widget would write to the shared change queue, and the app would send it on.
- An assistant asking the questions or logging answers.
- Editing the behaviour list from the phone.

[w-journal]: https://www.whoop.com/us/en/thelocker/the-whoop-journal/
[w-behaviour]: https://www.whoop.com/us/en/thelocker/a-new-way-to-see-insights-on-which-behaviors-affect-your-recovery/
[w-copy]: https://www.community.whoop.com/t/could-the-journal-remember-previous-days-data/2526
[o-tags]: https://support.ouraring.com/hc/en-us/articles/360038676993-Using-Tags
[o-smart]: https://ouraring.com/blog/made-for-members-april-2024/
[dcr-garmin]: https://www.dcrainmaker.com/2025/09/lifestyle-logging-journaling-health-status-vs-whoop-everything.html
[daylio]: https://daylio.net/
[careclinic]: https://careclinic.io/symptom-tracker/
[ema]: https://www.sciencedirect.com/org/science/article/pii/S1438887117001212
[apple-interactive]: https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities
