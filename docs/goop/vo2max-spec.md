# ghoops: VO2 max estimate and Cardio Fitness view

Status: draft for the lead and owner, 2026-12-02. Decision: [feature-pass-2026-12.md](feature-pass-2026-12.md) §5. Research and every citation: [vo2max-research.md](vo2max-research.md). Mockups: [mockups/vo2max.html](mockups/vo2max.html), with Simulator captures `mockups/screens/vo2max-1.png` to `vo2max-10.png` and the chart crops `vo2max-chart-1.png` to `-3.png` (§6.1).

## 0. In plain words

Google sends no VO2 max for the owner's band, so the Mac works out its own:

- **The formula:** 15.3 × maximum heart rate ÷ resting heart rate.
- **Maximum heart rate:** the one Strain already uses.
- **Resting heart rate:** the middle value of Fitbit's daily resting heart rate over the last 14 days.
- **Labelling:** the phone labels it `ghoops estimate`. When Google does send Fitbit's value, Fitbit's value wins.
- **Levels:** four, compared with lab tests of people of the same sex and age decade (FRIEND registry, 2022): Low, Below average, Above average, High.
- **The screen:** a Cardio Fitness screen shows the number, its level, a 3-month trend over the level bands, the gap to the next level with one general training suggestion, and a sheet that explains the sum.
- **No sex, no levels:** with no sex for baselines, or Prefer not to say, the number and trend stay and the levels go.

## 1. Decisions

| # | Decision | Why |
| --- | --- | --- |
| V1 | Use the heart rate ratio method, `VO2Factor` × HRmax ÷ HRrest, with `VO2Factor` = 15.3. | Feature pass §5; Uth 2004 ([research §3](vo2max-research.md#3-formula-and-accuracy)). |
| V1a | **Lead, 2026-12-02: `VO2Factor` depends on sex.** It is 15.3 for `male`, 14.5 for `female`, and 15.3 when sex is `not_stated` or unset. Both values reach the app in `score_constants.vo2_max`. | Uth 2005 (PubMed 16237622) measured PF = 14.5 mL·min⁻¹·kg⁻¹ for trained women against 15.3 for men, with an SEE of about 6.8%. The lead checked the abstract. Without it, women would be graded against female FRIEND bands with an estimate about 5% too high ([sex-dependence-audit.md](../v2/sex-dependence-audit.md)). |
| V2 | HRmax is that date's Strain maximum (scores.md §3.3), value and source. There is no separate window. | One maximum per day across ghoops. It already means the observed workout peak, with Tanaka's age formula as the fallback (research §3.1). |
| V3 | HRrest is the median of `daily-resting-heart-rate` over D−13 … D, with at least 7 values. | The median ignores outliers; 14 days follows WHOOP's minimum (research §3.2). |
| V4 | Fitbit's value wins whenever the existing rule finds one (a record dated D−30 … D). The ghoops estimate is still reported beside it. | Feature pass §5. Reporting both keeps the sum checkable. |
| V5 | Levels use the FRIEND 2022 treadmill percentiles for the person's sex and age decade. Low is below the 20th percentile, Below average runs from the 20th to the 50th, Above average from the 50th to the 80th, and High is the 80th and up. | Measured, current, the table Apple uses, and four levels fit the method's error (research §2). |
| V6 | Sex comes from the `Sex (for baselines)` input of onboarding-spec.md P14 (lead, 2026-12-02). Unset or Prefer not to say gives no levels. | Google's profile has no sex (research §2). |
| V7 | There is no bias correction. The info sheet shows the method's typical error (6.7). | The two studies disagree on bias, and neither generalises (research §3). |
| V8 | Values and edges are reported to 1 dp, as `vo2_max.value` already is. The level compares the 1 dp value with the 1 dp edges. | One precision on every screen and in every comparison, so a shown value never disagrees with its level. |
| V9 | Suggestions are fixed phone copy, one per level, and general only. They never mention risk, disease or the owner's health. | Feature pass §5 rules (research §4). |
| V10 | The lead recommends Direction 2, the Cardio Fitness screen (§6). | §10. |

## 2. The estimate (scores.md §8, as it will read)

Replace scores.md §8 with the text below.

> ## 8. VO2 max
>
> **Fitbit's value.** As before, the latest `daily-vo2-max` record dated D−30 … D gives `google` = `{value: vo2Max (1 dp), date, cardio_fitness_level, estimated}`.
>
> **ghoops's estimate** for date D:
>
> 1. `rest` = the median of the `daily-resting-heart-rate` values dated D−(`VO2RestingDays` − 1) … D, one per date. Conflicting values on one date count as missing (the §1.3 rule). With an even count, take the mean of the middle two. Fewer than `VO2RestingMinDays` values: no estimate, reason `insufficient_resting_hr`. `resting_days` reports the count in every case.
> 2. `max` = the maximum heart rate and source that date's Strain uses (§3.3: override, age-predicted, Fitbit zone peak, observed). None, or `max ≤ rest`: no estimate, reason `max_hr_unknown`.
> 3. `estimate` = `VO2Factor × max ÷ rest`, computed unrounded and reported to 1 dp.
>
> **Output.** If `google` exists: `value` = Google's value, `source` = `google_health`, and `date`, `cardio_fitness_level` and `estimated` come from Google. Otherwise, if an estimate exists: `value` = the estimate, `source` = `ghoops_estimate`, `date` = D, `cardio_fitness_level` = null and `estimated` = true. Otherwise `value` is null, `status` is `missing` and `reason` is the estimate's reason. The `estimate` object is present whenever step 3 ran, whichever value wins.
>
> **Level.** Take the person's sex from config `sex` (§0.1) and their age from `user/profile` (as §3.3 does). Find the FRIEND 2022 treadmill row for that sex and age decade (`VO2Norms`, §0). The rows cover ages 20 to 89. `level` is `low` when value < `below_average`, `below_average` when value < `above_average`, `above_average` when value < `high`, and `high` otherwise. It compares the 1 dp value with the 1 dp edges, and lower edges are inclusive. `to_next_level` = the next edge − value, to 1 dp, or null at `high`. With no level, `level_reason` explains why: `sex_unset`, `sex_not_stated`, `age_unknown` (profile not `ok` or no age) or `age_out_of_range`. `level` and `level_reason` are both null when `value` is null.
>
> These values are estimates for following a trend, not measurements. A lab test is the only exact measure (Uth 2004; Haller 2013).

### 2.1 Constants (scores.md §0, rows to add)

| Name | Value | Used in |
| --- | --- | --- |
| `VO2Factor` | 15.3 | §8. Reported in `score_constants.vo2_max`. |
| `VO2RestingDays`, `VO2RestingMinDays` | 14, 7 | §8. Reported in `score_constants.vo2_max`. |
| `VO2TypicalError` | 6.7 | §8 (display only; Haller 2013 SEE). Reported in `score_constants.vo2_max`. |
| `VO2Norms` | FRIEND 2022 treadmill 20th, 50th and 80th percentiles for men and women, ages 20–29 to 80–89 (the table in [research §2](vo2max-research.md#2-norm-table-friend-2022-treadmill)) | §8. The person's row is reported in `score_constants.vo2_max.levels`. |

The norm table is a `map[sex][decade]struct{P20, P50, P80 float64}` in `internal/score/constants.go`, with a test that it matches the 42 numbers in research §2.

### 2.2 §11 Sources: entries to add

Uth 2004 [U1], Haller 2013 [H1], Kaminsky 2022 (FRIEND) [N1] and Tanaka 2001 (already listed). Use the citations in research §6.

### 2.3 Worked example (synthetic; becomes the golden in §7)

`store_full` on 2026-03-10: the 14 resting heart rates from 2026-02-25 to 2026-03-10 sort to 54, 54, 54, 54, 55, 55, 56, 56, 57, 57, 58, 58, 58, 58. The median is 56. The maximum is 187 (`age_predicted_profile`, age 30). 15.3 × 187 ÷ 56 = 51.09, reported as **51.1**.

- With `sex` = `male`, the row is men 30–39 (29.8, 39.7, 50.0): `high`, `to_next_level` null.
- With `sex` = `female`, the row is women 30–39 (21.9, 28.3, 37.0): `high`.
- With no `sex`: `level` null, `level_reason` `sex_unset`.

## 3. Owner input: `sex` (shared with the onboarding rework)

onboarding-spec.md P14 adds `Sex (for baselines)` and leaves the key name to the spec rework. This spec proposes the key. **Whichever build lands first adds it, and the other reuses it.** The onboarding rework owns the phone's Profile sheet and the `trimp_profile` link. This spec only reads the key.

| Key | Type | Default | Valid | Effect |
| --- | --- | --- | --- | --- |
| `sex` | string or null | null | `"female"`, `"male"`, `"not_stated"` | `not_stated` is the stored form of Prefer not to say. It differs from null only so the phone stops asking (§6.5). The VO2 max levels are §8. The onboarding rework defines how `trimp_profile` follows it. |

- `ghoops config set sex male`, `config unset sex`. Invalid values exit 2.
- The key appears in config `values` and `defaults` and in every `score_config` (contract §5.1).
- It changes no score other than the VO2 max level and doesn't change `score_version` by itself.
- It is personal data, but no more sensitive than the heart rate the host already keeps (P14). It is never printed in `brief`.

## 4. Contract (contract.md)

Every change is additive. `schema_version` stays 3 and `score_version` becomes **3.2.0** (minor: new constants and new fields). `brief` is unchanged, so assistants need nothing.

### 4.1 `vo2_max` (§5.7)

Existing fields keep their meaning, apart from the new reason values. Add:

| Field | Type | Rule |
| --- | --- | --- |
| `source` | `"google_health"`, `"ghoops_estimate"` or null | §8 output |
| `level` | `"low"`, `"below_average"`, `"above_average"`, `"high"` or null | §8 level |
| `level_reason` | `"sex_unset"`, `"sex_not_stated"`, `"age_unknown"`, `"age_out_of_range"` or null | §8 level |
| `to_next_level` | `num?` (1 dp) | the next edge − value; null at `high` or without a level |
| `resting_days` | int | resting heart-rate values in the §8 window, 0 to 14 |
| `estimate` | object or null | `{value: num (1 dp), resting_hr_bpm: num (1 dp, the median), max_hr_bpm: int, max_hr_source: string}`, present whenever §8 step 3 ran |

- `reason` gains `insufficient_resting_hr` and `max_hr_unknown`. `no_data` stays valid from older Macs, and a client treats an unknown reason as missing.
- `estimated` is `true` for a ghoops estimate and keeps Google's flag for Fitbit's value.

### 4.2 `days` rows (§5.10)

| Field | Type | Rule |
| --- | --- | --- |
| `vo2_max` | `num?` (1 dp) | that date's `vo2_max.value` |
| `vo2_max_source` | string? | that date's `vo2_max.source` |

`summary` is unchanged. Build each row's estimate from the Strain row's maximum, which has already been computed. Calling `rates` a second time per row would undo the 2026-11 snapshot speed-up (acceptance.md, "Limiter: CPU in the score engine").

### 4.3 `score_constants.vo2_max` (§5.1.1)

| Field | Type | Rule |
| --- | --- | --- |
| `factor` | num | `VO2Factor` |
| `resting_days`, `resting_min_days` | int | `VO2RestingDays`, `VO2RestingMinDays` |
| `typical_error` | num | `VO2TypicalError` |
| `norm` | string | `"friend_2022_treadmill"` |
| `group` | object or null | `{sex: "female"\|"male", age_from: int, age_to: int}`, the row used. Null when there is no level row (§8 `level_reason`). |
| `levels` | object or null | `{below_average: num, above_average: num, high: num}`, the lowest value of each level for `group` (1 dp). Below `below_average` is `low`. Null with `group`. |

An older Mac omits `vo2_max`, and a client treats it as unknown: no levels, no error row, no count bar.

## 5. Engine numbers in the app

The app never holds 15.3, 14, 7, 6.7 or any FRIEND edge (the hard rule and [engine-numbers-spec.md](engine-numbers-spec.md)):

- **The level scale and chart bands** read `score_constants.vo2_max.levels`. When it is null, the card and screen draw no scale and no bands.
- **The count bar** ("3 of 7 days") reads `resting_days` and `resting_min_days`. With either missing, it is left out and only the sentence without numbers stays.
- **"Typical error ± 6.7"** reads `typical_error`. The row is left out without it.
- **"Middle value of 14 of 14 days"** reads `resting_days` and `score_constants.vo2_max.resting_days`.
- **The factor row** reads `factor`.
- **The group line** ("Men 30–39") reads `group`.
- **The gap** reads `to_next_level`. The phone does no arithmetic on the edges.
- **The level** reads `level`. The phone never classifies a value itself, even Fitbit's.
- **Suggestion copy** holds training advice ("4 hard 4-minute efforts"), not engine numbers. Those strings carry `// goop-lint: allow enginenumber: training advice`.

`EngineNumberTests` gains the FRIEND edges for the fixture rows, plus 15.3, as forbidden literals in app sources.

## 6. The phone (Direction 2)

### 6.1 Mockups

`docs/goop/mockups/vo2max.html` shows three directions in one column, at most 700 px wide. Every picture is a Simulator capture of the real SwiftUI app on Night ridge (second pass, 2026-12-02, after the owner rejected the HTML drawings). A Debug spike, never committed, supplied made-up values to the real `GoopTrendChart`, `GoopRangeSelector`, `GoopLevelScale`, `GoopCard`, `GoopSheet` and the inner-screen echo.

| PNG | Shows |
| --- | --- |
| `screens/vo2max-chart-1.png` to `-chart-3.png` | each direction's chart, cropped large |
| `screens/vo2max-1.png` | Direction 1: the Health tile with level and estimate label |
| `screens/vo2max-2.png` | Direction 1: Trend View with VO2 max chosen, the current level shaded |
| `screens/vo2max-3.png` | Direction 2: the Health card with the level scale |
| `screens/vo2max-4.png` | Direction 2: Cardio Fitness, top |
| `screens/vo2max-5.png` | Direction 2: scrolled: the gap card, all levels and the explanation rows |
| `screens/vo2max-6.png` | Direction 2: the info sheet |
| `screens/vo2max-7.png` | Direction 2: not enough data |
| `screens/vo2max-8.png` | Direction 3: VO2 max as a vital tile |
| `screens/vo2max-9.png`, `-10.png` | Direction 3: the unshaded chart and the level card |

**The chart is the app's own Trends chart, unchanged** (owner, 2026-12-02: "The thing I hated most in VO2 max design was the chart"):

- the same line, points, axes, labels, current-day column and W / M / 6M selector;
- the current level drawn with the same range shading the HRV trend uses for its typical range;
- the key naming that level (`ABOVE AVERAGE`) where the HRV trend says `TYPICAL RANGE`;
- all four levels shown only in a `GoopLevelScale` card, never as stacked bands.

This is the lighter version of Apple's Cardio Fitness chart, which shades the range of one chosen level, and of WHOOP, which shows the level in its own section under the trend.

The directions:

1. **A Trends metric.** The smallest build: `TrendMetricKey.vo2Max` in the Health group of the metric picker, with the current level shaded. The levels and advice sit inside a generic screen.
2. **A Cardio Fitness screen** (recommended). It is built from the trend screen's own parts: the summary and selector, a sentence, the shaded chart, a TO REACH ‹LEVEL› card, an ALL LEVELS scale card, rows that open the info sheet, and the info sheet itself.
3. **A vital tile and an unshaded chart.** VO2 max joins the Overnight Vitals grid. The chart has no shading, so it auto-scales and 0.4 mL/kg/min steps look large. The levels appear only in the card below the chart.

### 6.2 Health card (`vo2max-3`)

The `CARDIO FITNESS` tile in GoopHealthScreen becomes a `GoopCard` that pushes `.cardioFitness`:

- **Title row:** `CARDIO FITNESS` (`labelCard`) and `chevron.right`.
- **Value row:** the value in `valueStat` with `ml/kg/min` in `unit`, and the source on the right (`rowNote`, `text2`): `ghoops estimate` or `From Fitbit`.
- **Level:** the level in `labelSmall`, white, uppercase.
- **Scale:** a 4-segment `GoopLevelScale` with ranges, lit at `level`, and omitted when `levels` is null.
- **States:**
  - *Not enough data:* `—` in `text2`, "Needs resting heart rate on ‹min› of ‹days› days", a `GoopCountBar` and "‹n› of ‹min› days so far".
  - *`sex_unset`:* the value, no scale, and "Levels need your sex for baselines. Set it in More, Profile."
  - *`sex_not_stated` and `age_*`:* the value only, with no sentence.
- **Stale:** values at `Goop.Opacity.stale`, as everywhere else.

### 6.3 Cardio Fitness screen (`vo2max-4`, `-5`, `-7`)

`GoopCardioFitnessScreen`, route `.cardioFitness(end:)`, header `CARDIO FITNESS` with the `.info` button that opens §6.4. The layout is GoopTrendScreen's. Top to bottom:

1. **Summary**, laid out like `GoopAverage`:
   - the level in `labelSmall` (white), where Trends says AVERAGE;
   - the latest value in `valueAverage` with `ml/kg/min` in `unitLarge`;
   - the source as a `GoopChip`;
   - on the right, `GoopRangeSelector` (W / M / 6M, opening at M) and `GoopRangeNavigation`. A 1-year range comes with feature-pass §6.
   - With no value: `LATEST`, `—` in `text2` and the chip "No estimate yet".
2. **Sentence** (`body`, `bodyText`): "‹Level› for ‹group›. ‹to_next_level› more reaches ‹next level›." At High: "High for ‹group›." With no level, only the trend.
3. **Key and chart:** `GoopTypicalKey(trend: true)` with the level's name, then `GoopTrendChart(metric: .vo2Max, typical: <the level's lower edge>…<its upper edge>)`. No new chart code: VO2 max is a line metric with 1 decimal.
   - With no levels: no key and no shading.
   - Fitbit days draw as the same points; the source chip says which source the latest value has.
   - With no value in the range: `GoopPlaceholder` "No estimate in this range".
   - The shading always uses the current `levels` row (§10, Q5).
4. **TO REACH ‹NEXT LEVEL› card:** `to_next_level` in `valueRow` with `ml/kg/min more`, then the level's suggestion (`bodyMid`, `legendText`), then a `GoopFootnote`: "Fitness changes over weeks, not days."
   - At `high` the title is `STAY HIGH` and the number row is dropped.
   - With no level the title is `TO IMPROVE`, with the Below average suggestion.
   - With no value the card is hidden.
5. **ALL LEVELS card:** `GoopLevelHeader` and `GoopLevelScale` with the four ranges, today's level lit, then a footnote naming the group and the FRIEND registry. Hidden without `levels`.
6. **Rows:** `GoopRow`s `HOW IT'S ESTIMATED` and `WHEN FITBIT SENDS ONE`, both opening §6.4.

**Not enough data** (`vo2max-7`):
- the summary dash;
- a `RESTING HEART RATE` card with a `GoopCountBar` (`resting_min_days` segments, `resting_days` lit);
- the count in `valueRow` with `of ‹min› days`;
- the footnote "ghoops needs resting heart rate on ‹min› of the last ‹days› days. Wear your band overnight and it fills in by itself.";
- the placeholder and the rows.

For `max_hr_unknown`, the card instead says "ghoops needs your age or a maximum heart rate. Add them in More, Profile."

### 6.4 How it's estimated (`vo2max-6`)

A `GoopSheet` titled `VO2 MAX` (`vo2max-6`), built with the Numbers-In-Rows Rule:

- **THE ESTIMATE:** one sentence: "ghoops works out VO2 max from how high your heart rate can go and how low it rests." Then a `GoopBreakdown`:
  - `Maximum heart rate`, with the source as the note (`Age formula`, `Your workouts`, `Fitbit's zones`, `Your setting`), and `max_hr_bpm` bpm.
  - `Resting heart rate`, with "Middle value of ‹resting_days› of ‹days› days" as the note, and `resting_hr_bpm` bpm.
  - `Factor`, with "Uth and others" as the note, and `factor` (no year: §10.4).
  - The rule, then the `ESTIMATE` total in `valueHours` with `ml/kg/min`.
  - The parts multiply rather than add. The Breakdown Rule's "parts add up" fits a sum, so this sheet uses the rows without a swatch. Record it as an exception in DESIGN.md when building.
- **A `GoopSheetRow`:** `Typical error`, with the note "Published for this method", and `± typical_error`. Then the footnote "Estimates like this suit a slow trend and a rough level. A lab test is the only exact measure."
- **LEVELS:** `GoopLevelHeader` and `GoopLevelScale`, as on the Recovery sheet, then a footnote naming the group and "from the FRIEND registry's treadmill tests (2022)". Without levels: "Levels need your sex for baselines." for `sex_unset`, or "You chose not to give your sex, so ghoops shows no levels." for `sex_not_stated`.
- **WHEN FITBIT SENDS ONE:** "If Google sends Fitbit's own VO2 max, ghoops shows that instead and labels it From Fitbit." When Fitbit's value is showing, the breakdown above stays, under the title `GHOOPS'S ESTIMATE`, so the two can be compared.
- **`GoopFinePrint`:** `score ‹score_version›`.

When `estimate` is null, the breakdown is replaced by the not-enough-data sentence.

### 6.5 Suggestions (`VO2Text` in GHealthCore)

| Level | Copy |
| --- | --- |
| `low` | Build a base first: brisk walks or easy rides most days, adding time before speed. |
| `below_average` | Keep the easy days and add one harder session a week, where talking takes effort. |
| `above_average` | Add one interval session a week, such as 4 hard 4-minute efforts with 3 easy minutes between. |
| `high` | Keep mostly easy volume with one or two hard sessions, and change them every few weeks. |

- Always add "Fitness changes over weeks, not days."
- With `low` and `below_average`, also add "If you have a heart condition, check with a clinician before hard exercise."
- No copy says risk, disease, age, "healthy" or "unhealthy". A `VO2TextTests` case greps for those words.
- Level names in text are "Low", "Below average", "Above average" and "High". Labels are uppercase.

### 6.6 Tokens and flag

- **Tokens:** none new. `LevelScale.Tone` gains `trend`, which `Goop.levelColor` draws in `trendLine`, so every VO2 max segment is one hue and only today's is lit.
  - **DESIGN.md rule to add:** *VO2 max levels use one hue, `trendLine`; recovery's traffic light never appears.* A level is a position on a scale, not good or bad.
- **Flag:** `GoopFeature.vo2Max` (on in Debug, off in Release) hides the new card and screen. The Mac's fields land first and the old tile keeps working: it already shows `value` and `estimated` (spec.md §14). The last step removes the flag.
- **Accessibility:**
  - The card reads "Cardio fitness, 46.1 millilitres per kilogram per minute, above average, ghoops estimate".
  - The chart keeps `GoopTrendChart`'s `accessibilityChartDescriptor`.
  - At accessibility sizes, the summary stacks as Trends does.

## 7. Fixtures and goldens

| Fixture | Input | Command | Shows |
| --- | --- | --- | --- |
| `day_full.json`, `snapshot.json`, `days_full.json`, `days_unstaged.json`, every golden with a `day` or `days` body (regenerate) | as now | as now | `vo2_max` becomes `available`, `ghoops_estimate`, 51.1 on 2026-03-10, `level_reason` `sex_unset`, `resting_days` 14. Rows gain `vo2_max`. `score_constants.vo2_max` has `group` and `levels` null. `score_version` 3.2.0. |
| `day_vo2_male.json` (new) | `store_full`, config `sex` `male` | `day --date 2026-03-10` | the §2.3 example: group men 30–39, edges 29.8, 39.7, 50.0, `high`, `to_next_level` null |
| `day_vo2_google.json` (new) | `store_vo2_google` (new): `store_full` plus one synthetic `daily-vo2-max` record dated 2026-03-08, value 44.5, `estimated` true | `day --date 2026-03-10` with `sex` `male` | `google_health`, 44.5, `above_average` for men 30–39 (39.7 ≤ 44.5 < 50.0), `to_next_level` 5.5, `estimate.value` 51.1 still present, `cardio_fitness_level` as stored |
| `day_new_user.json` (regenerate) | `store_new_user` | as now | `missing`, `insufficient_resting_hr`, `resting_days` 4, `level` null |
| `scores/vo2_max.json` (new vector file) | none | pure function | the median with even and odd counts; 6 of 14 days → `insufficient_resting_hr`; `max ≤ rest` → `max_hr_unknown`; every level edge for both sexes at the edge and 0.1 below it; ages 19, 20, 89 and 90; `not_stated`; Fitbit's value inside and just outside D−30; a conflicting resting value counted as missing |
| `preview/snapshot_vo2_building.json`, `preview/snapshot_vo2_google.json`, `preview/snapshot_vo2_nosex.json` (new) | built from the stores above | `snapshot` | the app's `-GHealthFixture vo2_building`, `vo2_google` and `vo2_nosex` sets. The default fixtures cover the estimate state. |

No new body `kind` is added, so `everyContractFixtureDecodes` needs no new case. The new optional fields still go into the GHealthCore models in the same commit as the goldens. `fixtures/v2/README.md` gains a "VO2 max" section.

## 8. Tests

**Go**

- `scores/vo2_max.json` vectors through the pure function.
- A table test that `VO2Norms` equals research §2.
- `score_constants.vo2_max` is present on every body that carries `score_constants`, with `levels` null for no sex.
- Config: `sex` accepts the three values, rejects others (exit 2) and unsets to null. It appears in `score_config`.
- `days` rows: `vo2_max` equals that date's `day` value for every row of `days_full`.
- Performance: a benchmark guard that the snapshot build doesn't call `rates` more often than before (count the calls in a test hook, as the 2026-11 fix did).
- `make check` and `verify-ghealth` captures for `day`, `days` and `snapshot` at the reference time.

**GHealthCore**

- Bodies from an older Mac, without the new fields, decode. Bodies with them decode into the model.
- `VO2Text`: the copy per level, the extra lines, the forbidden words, and the states (estimate, Google, building, `sex_unset`, `sex_not_stated`, `max_hr_unknown`).
- `EngineNumberTests` additions (§5).
- `TrendMetricKey.vo2Max` reads `DayRow.vo2Max`, is a line metric with 1 decimal, and appears in the Health group.

**UI (Simulator, `verify-ios`)**

- With fixture sets `default`, `vo2_building`, `vo2_google` and `vo2_nosex`: the card's identifiers and texts, pushing the screen, the sheet sections, no bands in `vo2_nosex`, and `—` with the count bar in `vo2_building`.
- Accessibility 5: the card and screen stack, nothing truncates.
- Captures compared with `vo2max-3` to `-7` and `vo2max-chart-2`.

## 9. Build steps (each one green on trunk)

1. **Engine and contract** (Go only): constants, §8, the `vo2_max` fields, the `days` fields, `score_constants.vo2_max`, the `sex` config key (unless the onboarding rework has landed it), goldens, vectors and `score_version` 3.2.0. Update the GHealthCore models for the new optional fields in the same commit. The app is unchanged, and the old tile shows the estimate with "estimated".
2. **GHealthCore:** `VO2Text`, `DayRow.vo2Max`, `TrendMetricKey.vo2Max`, `LevelScale.Tone.trend` and the preview fixtures.
3. **App, behind `GoopFeature.vo2Max`:** the card, the screen (existing chart and parts, plus a `label` on `GoopTypicalKey`) and the sheet. Then UI tests and renders.
4. **Owner check on the phone,** then remove the flag and update DESIGN.md (tokens, ramp rule, the breakdown exception) and spec.md §14.

Install note: step 1 changes `score_version` but not `schema_version`, so assistant pins hold.

## 10. Recommendation and open questions

**Recommendation: build Direction 2.** It is what the owner asked for: a trend chart with suggestions per fitness level, like WHOOP and Apple Watch. It shows the number, its level and the next step on one screen, and keeps the caveats one tap away in a receipt the owner can check. Direction 1 is cheaper, but it hides the levels in a generic Trends screen. Direction 3's unshaded chart zooms in until small steps look like swings, and its levels sit apart from the line.

Questions for the owner, each with the recommended answer first:

1. **Which direction?** *Recommended: 2, the Cardio Fitness screen.* Then 1, or 3.
2. **Should ghoops nudge for sex when it is unset?** *Recommended: yes, one line on the card and screen ("Set it in More, Profile"), and nothing once Prefer not to say is chosen.* Or never nudge.
3. **Correct the estimate for the method's known bias?** *Recommended: no. Show the typical error in the sheet instead.* Or add about 5, as Haller 2013 suggests, which would raise every value by that amount.
4. **Notify when the level is Low, as Apple Watch does?** *Recommended: no.* ghoops has no notifications for scores, and a Low estimate can be off by a full level. Or add one later with the bedtime nudge's permission flow.
5. **Bands when a year's chart crosses a birthday into a new decade?** *Recommended: draw the current row only. It is simple and rare.* Or draw each day against its own decade's edges, which needs a row per date in `days`.

Spec questions the lead answered while drafting: the HRmax window (reuse §3.3, V2), smoothing (a 14-day median, V3), precision (1 dp, V8) and the norm table (FRIEND 2022 treadmill, V5).

### 10.1 Answers, 2026-12-02

1. **Direction:** the owner chose **2, the Cardio Fitness screen, with the chart from Direction 1** (`vo2max-chart-1.png`). The screen opens on `W`, which shows the day labels, the value printed over each point and today's highlighted column, exactly as Trends draws a week. `M` and `6M` stay, and `Y` comes when Trends gains it (feature-pass §6). §6.3 changes to match.
2. **Nudge for sex when it's unset:** yes, as recommended (lead).
3. **Bias correction:** none. Show the typical error in the sheet (lead).
4. **Low-level notification:** no (lead).
5. **Decade crossing:** draw the current row only (lead).

### 10.2 Lead fixes from the onboarding rework (onboarding-spec "Conflicts for the lead", 2026-12-02)

- **§3 is wrong where it says `sex` changes no score.** `sex` also picks the TRIMP model (onboarding-spec P14, P17). The VO2 max step and onboarding O2 share one `score_version` bump to 3.2.0 (onboarding-spec P22).
- **§8: the VO2 max level's age is the engine's age.** That is `birth_year` first (onboarding-spec P3), then Google's profile. It is not Google's profile alone.
- **§9 step 3 adds the extra VO2 max sentence to the sex footnote,** as the onboarding critique gives it.
- **Order:** whichever build lands first adds the `sex` key and creates `ios/GHealth/App/GoopFeature.swift`. The second builds on it.

### 10.3 Lead answer to the step 2 builder, 2026-12-03

Step 2 may make the two small app edits that GHealthCore's new types need:
- `Goop.levelColor` maps `.trend` to the existing `Color.trendLine` token (§6.6).
- Step 2 adds `GoopFeature.vo2Max` now instead of in step 3: true in Debug, false in Release. `GoopMetricPicker` lists `.vo2Max` only while that flag is on, so Release shows no change until step 3 ships the Cardio Fitness screen and its last step removes the flag.

Step 2 needs no Simulator. The `mac` CI job's `make ios-build` proves the app compiles.

### 10.4 Lead answers to the step 3 builder, 2026-12-03

- **Factor citation:** the sheet's factor note reads `Uth and others`, with no year. 15.3 comes from the 2004 paper and 14.5 from the 2005 one, and the phone doesn't pick a source.
- **Sex nudge:** tapping "Set it in More, Profile." opens the PROFILE sheet, the same sheet More opens.
- **Builder decisions 1 to 8:** accepted.
- **Step 4 order:** the flag comes off before the owner's phone check, not after. The owner approved the direction and chart on 2026-12-02, and one Release install lets them check everything at once. Anything they reject at the check goes back to the step that built it.
