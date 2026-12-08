# ghoops: bedtime reminder

Status: written 2026-12-02 for the feature pass ([feature-pass-2026-12.md](feature-pass-2026-12.md) §3). Phone only. No host change.

When the owner turns on `Bedtime reminder` in More, the phone schedules one local notification 30 minutes before tonight's suggested bedtime from the Sleep planner. The switch is off by default. The phone asks for notification permission only when the owner turns it on. The notification carries no health value. When the host sends no plan for tonight, nothing is scheduled, and the phone never works out a bedtime itself.

## 1. What other apps do

| App | Reminder |
| --- | --- |
| Oura | Bedtime Guidance uses typical wake times and the recommended amount of sleep, and the app notifies the member when their ideal bedtime is approaching ([Oura, Bedtime Guidance][oura-guidance]). The notification comes one hour before the suggested bedtime and can be managed in notification settings ([Oura, Managing Your Notifications][oura-notify]). |
| Apple Health | The Sleep schedule has a Wind Down period before bedtime and a "Bedtime reminders" switch under Sleep > Full Schedule & Options ([Apple, Sleep options][apple-sleep]). |

ghoops follows Oura's model, a reminder from a computed bedtime, with Apple's opt-in switch. Its lead time is 30 minutes, as the owner chose, where Oura's is an hour.

## 2. Inputs

- **The plan:** `snapshot.day.sleep_plan` (scores.md §4.11, contract §5.2.3). It exists only while cycle D is `open`, and it plans the night ending D+1.
- **The suggested bedtime** is the `bedtime` of the goal with `pct` 100, the same bedtime `brief` reports (contract, brief table: "`bedtime` (100% goal, or null)"). The Sleep screen's 85 % and 70 % choices are a view the owner picks on the screen. They don't change the reminder.
- **Lead time:** 30 minutes. This is a phone display rule, not an engine number (feature pass §3). It lives in `BedtimeReminder.leadMinutes` in GHealthCore with `// goop-lint: allow enginenumber: bedtime reminder lead time, bedtime-reminder-spec.md §2`.

## 3. The decision

`BedtimeReminder.decision(plan: SleepPlan?, now: Date) -> Decision` in GHealthCore is a pure function:

| Case | Result |
| --- | --- |
| `plan` is nil, `status` is not `ok`, or there is no 100 % goal | `.none(.noPlan)` |
| `fire = bedtime − 30 min` is not after `now` | `.none(.passed)` |
| `fire` is more than 24 hours after `now` | `.none(.noPlan)` (a plan that far ahead isn't tonight's) |
| otherwise | `.schedule(fire: Date)` |

The bedtime is an absolute instant (contract Time, UTC), so the fire time is too. Schedule it with `UNTimeIntervalNotificationTrigger(timeInterval: fire − now, repeats: false)`, which doesn't shift if the phone's time zone changes.

## 4. Scheduling

- **One request,** identifier `io.ghealth.bedtime-reminder`. Each new decision replaces it: `.schedule` adds it again (adding with the same identifier replaces the old one), and `.none` removes the pending request.
- **When the phone decides again:**
  - each time a snapshot is applied: a foreground load, pull to refresh, or the background refresh (`BackgroundRefresh`);
  - when the switch turns on or off;
  - when the app comes to the foreground, after it checks the permission (§5).

  The planner's bedtime moves during the day as Strain and naps change. The latest snapshot the phone has is the one that counts.
- **Off:** turning the switch off removes the pending request.
- **Fixture mode** never schedules or removes real notifications. The More caption still uses the fixture's plan and `model.now`, so UI tests can check it.
- **Stale data:** a cached snapshot from an earlier cycle either has no plan or a bedtime in the past, so the decision is `.none`. A plan from this morning that the phone hasn't refreshed since still schedules. The reminder is never earlier than the latest plan the phone holds.

## 5. Permission

- The app asks only when the owner turns the switch on, and only while the status is `notDetermined`: `requestAuthorization(options: [.alert, .sound])`. No badge.
- **Granted** (including provisional): the switch stays on and the phone schedules.
- **Denied, now or before:** the switch goes back to off, and the row's caption reads `Notifications for ghoops are off in iOS Settings.` An `OPEN SETTINGS` `GoopRow` with a push chevron appears under it and opens `UIApplication.openNotificationSettingsURLString`.
- **Revoked later in iOS Settings while the switch is on:** the stored choice stays on, so the reminder returns once the owner allows notifications again. Until then the caption is the denied one, the `OPEN SETTINGS` row shows, and nothing is scheduled.
- The app asks at no other time: not at launch, not at pairing, not in setup.

## 6. The notification

- **Title:** `Bedtime soon`
- **Body:** `Your suggested bedtime is in 30 minutes.` The "30" comes from `BedtimeReminder.leadMinutes`.
- No clock time, no hours of sleep, no score and no host name. Anyone who can see the Lock Screen learns only that a reminder fired.
- Default sound, `interruptionLevel` `.active`, no badge, no actions, `threadIdentifier` `bedtime`.
- **Tap:** opens the app on the Sleep screen for the default date. The app becomes the `UNUserNotificationCenter` delegate in `GHealthApp`, and that delegate runs the navigation for this identifier only. While the app is open, the notification shows as a banner (`willPresent` returns `.banner, .sound`).

## 7. More

A new section `REMINDERS`, between `APPEARANCE` and `ABOUT`:

- **Row:** `GoopRow` titled `BEDTIME REMINDER` holding a system `Toggle` tinted `strain`. Accessibility label `Bedtime reminder`; identifier `bedtime-reminder-switch`. Default off, stored as `bedtime.reminder.enabled` (`Bool`) in standard `UserDefaults`.
- **Caption** under it, in the section's `caption` style. `BedtimeReminderText.caption(...)` in GHealthCore builds it. `{host}` follows The Host-Name Rule ("your ghoops host" when no name is known). `30` comes from `leadMinutes`; the time uses `GoopFormat.time`.

| State | Caption |
| --- | --- |
| Off | `A notification 30 minutes before tonight's suggested bedtime.` |
| On, `.schedule` | `Tonight's reminder is at 21:49.` (the synthetic `fresh` plan: 100 % bedtime 22:19) |
| On, `.none(.noPlan)` | `No reminder yet. It needs tonight's sleep plan from {host}.` |
| On, `.none(.passed)` | `No reminder tonight. The time has passed.` |
| Permission denied | `Notifications for ghoops are off in iOS Settings.` plus the `OPEN SETTINGS` row |

The caption shows a clock time inside the app only, never in the notification.

## 8. Host

No change. `sleep_plan` is already in `snapshot.day`. `schema_version` stays 3. `score_version` doesn't change. No fixture body changes.

## 9. Fixtures and tests

- **Fixtures:** no new fixture kind. Tests use the existing `day_full` plan (golden goal of 100 %) and the `sleep_plan.json` vectors, including `two_nights` (unavailable) and `zero_efficiency` (no goals).
- **GHealthCore** `BedtimeReminderTests`:
  - `day_full` plan at a `now` before the fire time → `.schedule` at the 100 % bedtime minus 30 minutes;
  - `now` exactly at the fire time and one second after → `.passed`;
  - plan nil, `unavailable`, and `goals` empty → `.noPlan`;
  - a plan whose 100 % goal is missing but 85 % exists → `.noPlan` (never another goal);
  - a bedtime 25 hours ahead → `.noPlan`;
  - `spring_forward` goal vector → fire is exactly 30 × 60 s before the instant;
  - every caption state, with a host name and without one.
- **App:** a `NotificationScheduling` protocol over `UNUserNotificationCenter` (authorization status, request, add, remove). The live type wraps the centre; a fake in the app's unit tests records calls. Tests: switch on with `notDetermined` → one request, then one add; denied → no add, switch off; switch off → remove; a new snapshot without a plan → remove; fixture mode → no calls.
- **UI** (`fresh` fixture set): `testBedtimeReminderRow`: More shows `bedtime-reminder-switch`, off, with the off caption. The permission alert isn't driven in UI tests. The owner checks it on the phone (§10, BR3).
- **Captures:** `bedtime-reminder-more-off`, `bedtime-reminder-more-on` (Debug launch argument `-bedtime.reminder.enabled YES` with the `fresh` plan).

## 10. Plan

| Step | Who | What | Done when |
| --- | --- | --- | --- |
| BR1 | Opus (high) | GHealthCore `BedtimeReminder` (decision, `leadMinutes`) and `BedtimeReminderText`, with their tests. The goop lint stays clean with the one allow-listed line. | `make ios-core-test` passes. |
| BR2 | Opus (high) | The `NotificationScheduling` wrapper, scheduling hooks in `AppModel` and `BackgroundRefresh`, the notification delegate and tap routing, the More section, and the DESIGN.md switch rule (journal-hide-spec.md §4, whichever lands first). Unit and UI tests, captures. No flag: the switch is off by default, so nothing changes until the owner turns it on. | `make ios-test` passes with the one known skip. |
| BR3 | Lead with the owner | Phone install. The owner turns the switch on, allows notifications, and checks that the caption shows a time. The next evening they confirm the notification came, opened Sleep and showed no value on the Lock Screen. | Recorded in `acceptance.md`, with no times or values. |

## 11. Open questions for the lead

1. **Which goal is the "suggested bedtime"?** **Recommended: always the 100 % goal,** as `brief` uses. Following the goal last picked on the Sleep screen would make a transient view choice change a notification.
2. **Put the bedtime clock time in the notification?** It isn't strictly a health value, but it comes from sleep need and shows on the Lock Screen. **Recommended: no.** "In 30 minutes" says all the owner needs to act on.
3. **Remind when the reminder time has passed but bedtime hasn't?** For example, the phone refreshes at 22:20 with a 22:30 bedtime. **Recommended: no.** A late reminder is noise, and the caption says the time has passed.
4. **Silence the reminder while a live activity runs?** **Recommended: no, for now.** The owner rarely trains at bedtime, and it adds a rule to test. Revisit if it happens.

[oura-guidance]: https://support.ouraring.com/hc/articles/360025445154-Bedtime-Guidance
[oura-notify]: https://support.ouraring.com/hc/articles/360025579173-Managing-Your-Notifications
[apple-sleep]: https://support.apple.com/en-hk/guide/ipod-touch/iph7d4d2b690/ios

## Lead answers, 2026-12-02

All four recommendations are accepted:

- The reminder always uses the 100% goal.
- The notification shows no clock time.
- There is no late reminder.
- It is not silenced during a live workout.
