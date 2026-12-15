package v2report

import (
	"fmt"
	"math"
	"strconv"
	"strings"
	"time"
	_ "time/tzdata"
	"unicode"

	"github.com/dhruvkelawala/ghoops/internal/activities"
)

// BriefTextOptions configures plain-text brief rendering.
type BriefTextOptions struct {
	NoNote bool
}

// FormatBriefText renders a values-mode Brief as a compact plain-text summary.
func FormatBriefText(b Brief) string {
	return FormatBriefTextWithOptions(b, BriefTextOptions{})
}

// FormatBriefTextWithOptions renders a values-mode Brief as a compact plain-text summary.
func FormatBriefTextWithOptions(b Brief, opts BriefTextOptions) string {
	loc := briefLocation(b.Timezone)
	stale := b.Freshness.CollectorStale || (b.Freshness.DeviceStale != nil && *b.Freshness.DeviceStale)
	hasBedtime := b.Plan != nil && b.Plan.BriefPlanValues != nil && b.Plan.Bedtime != nil
	bedtimeStr := ""
	needMinutes := 0
	if hasBedtime {
		bedtimeStr = b.Plan.Bedtime.In(loc).Format("15:04")
		needMinutes = b.Plan.Need
	}

	var lines []string
	switch b.Part {
	case "week":
		if line := formatWeekSleep(b, hasBedtime, bedtimeStr); line != "" {
			lines = append(lines, line)
		}
		if line := formatWeekRecovery(b.Trend); line != "" {
			lines = append(lines, line)
		}
		if line := formatWeekTraining(b.Week); line != "" {
			lines = append(lines, line)
		}
		if line := formatWeekActivity(b.Week, b.Trend.RestingHR); line != "" {
			lines = append(lines, line)
		}
		lines = append(lines, formatWeekTomorrow(b, stale))
	case "evening":
		lines = append(lines, formatBriefRecovery(b.Recovery)+" · "+formatBriefStrain(b.Strain, b.Target))
		if workouts := formatBriefWorkouts(b.Workouts); workouts != "" {
			lines = append(lines, workouts)
		}
		if hasBedtime {
			lines = append(lines, fmt.Sprintf("Bed by %s for 100%% sleep (need %s)", bedtimeStr, formatDurationMinutes(needMinutes)))
		}
		lines = append(lines, formatEveningTip(b, stale, hasBedtime, bedtimeStr))
	default:
		lines = append(lines, formatBriefRecovery(b.Recovery)+" · "+formatBriefSleep(b.Sleep))
		if b.Target.BriefTargetValues != nil && b.Target.Low != nil && b.Target.High != nil {
			line := fmt.Sprintf("Target strain today %.1f–%.1f", *b.Target.Low, *b.Target.High)
			if b.Target.Intent != "" {
				line += fmt.Sprintf(" (%s)", b.Target.Intent)
			}
			lines = append(lines, line)
		}
		if tip := formatMorningTip(b, stale); tip != "" {
			lines = append(lines, tip)
		}
	}
	if note := formatBriefNote(b, loc, stale, opts.NoNote); note != "" {
		lines = append(lines, note)
	}
	return strings.Join(lines, "\n") + "\n"
}

func briefLocation(name string) *time.Location {
	if name == "" {
		return time.UTC
	}
	loc, err := time.LoadLocation(name)
	if err != nil {
		return time.UTC
	}
	return loc
}

func formatBriefRecovery(r BriefRecovery) string {
	if r.BriefRecoveryValues != nil && r.Value != nil {
		label := ""
		if r.Band != nil {
			label = *r.Band
		}
		if r.Calibrating {
			if label != "" {
				label += " calibrating"
			} else {
				label = "calibrating"
			}
		}
		if label != "" {
			return fmt.Sprintf("Recovery %.0f%% (%s)", *r.Value, label)
		}
		return fmt.Sprintf("Recovery %.0f%%", *r.Value)
	}
	detail := r.Status
	if r.Reason != nil && *r.Reason != "" {
		if detail != "" {
			detail += ": " + *r.Reason
		} else {
			detail = *r.Reason
		}
	}
	if detail != "" {
		return fmt.Sprintf("Recovery — (%s)", detail)
	}
	return "Recovery —"
}

func formatBriefStrain(s BriefStrain, t BriefTarget) string {
	if s.BriefStrainValues == nil || s.Value == nil {
		return "Strain —"
	}
	out := fmt.Sprintf("Strain %.1f", *s.Value)
	if s.Status == "in_progress" {
		out += " so far"
	}
	if t.Position != nil && *t.Position != "" && t.BriefTargetValues != nil && t.Low != nil && t.High != nil {
		out += fmt.Sprintf(", %s today's target %.1f–%.1f", *t.Position, *t.Low, *t.High)
	}
	return out
}

func formatBriefSleep(s BriefSleep) string {
	if s.BriefSleepValues == nil || s.Performance == nil {
		return "Sleep —"
	}
	if s.Asleep != nil {
		return fmt.Sprintf("Sleep %.0f%% (%s asleep)", *s.Performance, formatDurationMinutes(*s.Asleep))
	}
	return fmt.Sprintf("Sleep %.0f%%", *s.Performance)
}

func formatBriefWorkouts(workouts []BriefWorkout) string {
	var recorded []BriefWorkout
	detected := 0
	for _, w := range workouts {
		switch w.Kind {
		case "recorded", "goop":
			recorded = append(recorded, w)
		case "detected":
			detected++
		}
	}
	if len(recorded) == 0 && detected == 0 {
		return ""
	}
	recordedPart := fmt.Sprintf("%d recorded", len(recorded))
	if len(recorded) > 0 {
		shown := min(len(recorded), 2)
		items := make([]string, 0, shown+1)
		for _, w := range recorded[:shown] {
			items = append(items, formatBriefWorkoutEntry(w))
		}
		if extra := len(recorded) - shown; extra > 0 {
			items = append(items, fmt.Sprintf("+%d more", extra))
		}
		recordedPart += " (" + strings.Join(items, "; ") + ")"
	}
	return fmt.Sprintf("Workouts: %s · %d detected", recordedPart, detected)
}

func formatBriefWorkoutEntry(w BriefWorkout) string {
	name := formatExerciseName(w.Type, w.Category)
	if w.BriefWorkoutValues == nil {
		return name
	}
	mins := int(math.Round(w.Elapsed))
	if w.Strain != nil {
		return fmt.Sprintf("%s %d min, strain %.1f", name, mins, *w.Strain)
	}
	return fmt.Sprintf("%s %d min, strain —", name, mins)
}

func formatExerciseName(exerciseType *string, category string) string {
	if exerciseType != nil && *exerciseType != "" {
		if sport, ok := activities.Sports[*exerciseType]; ok {
			return sport
		}
		return titleCaseWords(*exerciseType)
	}
	if category != "" {
		return titleCaseWords(category)
	}
	return "Workout"
}

func titleCaseWords(raw string) string {
	parts := strings.Split(raw, "_")
	out := make([]string, 0, len(parts))
	for _, part := range parts {
		if part == "" {
			continue
		}
		runes := []rune(strings.ToLower(part))
		runes[0] = unicode.ToUpper(runes[0])
		out = append(out, string(runes))
	}
	if len(out) == 0 {
		return "Workout"
	}
	return strings.Join(out, " ")
}

func formatDurationMinutes(minutes int) string {
	if minutes < 0 {
		minutes = 0
	}
	h := minutes / 60
	m := minutes % 60
	switch {
	case h == 0:
		return fmt.Sprintf("%d min", m)
	case m == 0:
		return fmt.Sprintf("%d h", h)
	default:
		return fmt.Sprintf("%d h %d min", h, m)
	}
}

func formatEveningTip(b Brief, stale, hasBedtime bool, bedtimeStr string) string {
	switch {
	case stale:
		return "Tip: Data may be old; open the Fitbit app to sync."
	case len(b.Adverse) > 0:
		return "Tip: Some overnight vitals were outside your usual range; take it easy tonight."
	case b.Recovery.Band != nil && *b.Recovery.Band == "low":
		return "Tip: Recovery is low; protect your sleep tonight."
	case b.Target.Position != nil && *b.Target.Position == "above":
		return "Tip: Strain is over target; give tonight's sleep its full window."
	case b.Target.Position != nil && *b.Target.Position == "below":
		return "Tip: Strain is under target; an easy walk still fits, then wind down."
	case hasBedtime:
		return fmt.Sprintf("Tip: On track; aim for bed by %s.", bedtimeStr)
	default:
		return "Tip: On track."
	}
}

func formatMorningTip(b Brief, stale bool) string {
	switch {
	case stale:
		return "Tip: Data may be old; open the Fitbit app to sync."
	case len(b.Adverse) > 0:
		return "Tip: Some overnight vitals were outside your usual range; take it easy today."
	case b.Recovery.Band != nil && *b.Recovery.Band == "low":
		return "Tip: Recovery is low; keep today light."
	case b.Recovery.Band != nil && *b.Recovery.Band == "medium":
		return "Tip: Recovery is moderate; aim for the middle of your target."
	case b.Recovery.Band != nil && *b.Recovery.Band == "high":
		return "Tip: Recovery is high; a harder session fits today."
	default:
		return ""
	}
}

func formatBriefNote(b Brief, loc *time.Location, stale, noNote bool) string {
	if noNote {
		var parts []string
		if b.Synthetic {
			parts = append(parts, "Synthetic data.")
		}
		if b.Freshness.Collected == nil {
			parts = append(parts, "Not synced yet.")
		} else if stale {
			parts = append(parts, "Stale, last sync "+formatSyncTime(b, loc)+".")
		}
		if len(parts) == 0 {
			return ""
		}
		return "Note: " + strings.Join(parts, " ")
	}
	var sb strings.Builder
	sb.WriteString("Note: ")
	if b.Synthetic {
		sb.WriteString("Synthetic data. ")
	}
	sb.WriteString("ghoops estimates, not medical advice. Strain uses Banister's formula, not WHOOP's. ")
	if b.Freshness.Collected == nil {
		sb.WriteString("Not synced yet.")
		return sb.String()
	}
	if stale {
		sb.WriteString("Stale, last sync ")
	} else {
		sb.WriteString("Synced ")
	}
	sb.WriteString(formatSyncTime(b, loc))
	sb.WriteByte('.')
	return sb.String()
}

func formatSyncTime(b Brief, loc *time.Location) string {
	collected := b.Freshness.Collected.In(loc)
	today := b.Date
	if !b.GeneratedAt.IsZero() {
		today = b.GeneratedAt.In(loc).Format("2006-01-02")
	}
	if collected.Format("2006-01-02") != today {
		return collected.Format("2006-01-02 15:04")
	}
	return collected.Format("15:04")
}

func formatWeekSleep(b Brief, hasBedtime bool, bedtimeStr string) string {
	hasAsleep := b.Trend.Asleep.BriefTrendValues != nil && b.Trend.Asleep.Mean7 != nil
	hasMeanBed := b.SleepTiming != nil && b.SleepTiming.BriefSleepTimingValues != nil && b.SleepTiming.MeanBedtime != nil
	hasSpread := b.SleepTiming != nil && b.SleepTiming.BriefSleepTimingValues != nil && b.SleepTiming.SpreadMinutes != nil
	if !hasAsleep && !hasMeanBed && !hasSpread && !hasBedtime {
		return ""
	}
	asleepPart := "asleep —"
	if hasAsleep {
		asleepPart = formatDurationMinutes(int(math.Round(*b.Trend.Asleep.Mean7))) + " asleep"
	}
	bedPart := "bed —"
	if hasMeanBed {
		bedPart = "bed " + *b.SleepTiming.MeanBedtime + " avg"
	}
	spreadPart := "spread —"
	if hasSpread {
		spreadPart = fmt.Sprintf("spread %d min", *b.SleepTiming.SpreadMinutes)
	}
	parts := []string{asleepPart, bedPart + ", " + spreadPart}
	if hasBedtime {
		parts = append(parts, "tonight's goal "+bedtimeStr)
	}
	return "Sleep 7-day: " + strings.Join(parts, " · ")
}

func formatWeekRecovery(t BriefTrends) string {
	hasRec := t.Recovery.BriefTrendValues != nil && t.Recovery.Mean7 != nil
	hasHRV := t.HRV.BriefTrendValues != nil && t.HRV.Mean7 != nil
	hasNHR := t.NonREMHR.BriefTrendValues != nil && t.NonREMHR.Mean7 != nil
	if !hasRec && !hasHRV && !hasNHR {
		return ""
	}
	return strings.Join([]string{
		formatTrendMetric("Recovery", "%", "%", t.Recovery),
		formatTrendMetric("HRV", " ms", "", t.HRV),
		formatTrendMetric("Non-REM HR", " bpm", "", t.NonREMHR),
	}, " · ")
}

func formatTrendMetric(label, unit, mean30Unit string, tr BriefTrend) string {
	if tr.BriefTrendValues == nil || tr.Mean7 == nil {
		return label + " —"
	}
	out := fmt.Sprintf("%s %.1f%s", label, *tr.Mean7, unit)
	if tr.Mean30 != nil {
		if tr.Direction != nil && *tr.Direction != "" {
			out += fmt.Sprintf(" (30-day %.1f%s, %s)", *tr.Mean30, mean30Unit, *tr.Direction)
		} else {
			out += fmt.Sprintf(" (30-day %.1f%s)", *tr.Mean30, mean30Unit)
		}
	}
	return out
}

func formatWeekTraining(w *BriefWeek) string {
	if w == nil {
		return ""
	}
	hasWorkouts := w.Workouts.Total > 0 || w.Workouts.Detected > 0
	hasZones := w.Metrics != nil && w.Metrics.Zones45.Value != nil
	hasZonesLast := w.Metrics != nil && w.Metrics.Zones45.LastWeek != nil
	hasStrain := w.Metrics != nil && w.Metrics.Strain.Value != nil
	if !hasWorkouts && !hasZones && !hasZonesLast && !hasStrain {
		return ""
	}
	sessionWord := "sessions"
	if w.Workouts.Total == 1 {
		sessionWord = "session"
	}
	sessionsPart := fmt.Sprintf("%d %s + %d detected", w.Workouts.Total, sessionWord, w.Workouts.Detected)
	zonesPart := "zone 4–5 —"
	switch {
	case hasZones && hasZonesLast:
		zonesPart = fmt.Sprintf("zone 4–5 %.0f min (last week %.0f)", *w.Metrics.Zones45.Value, *w.Metrics.Zones45.LastWeek)
	case hasZones:
		zonesPart = fmt.Sprintf("zone 4–5 %.0f min (last week —)", *w.Metrics.Zones45.Value)
	case hasZonesLast:
		zonesPart = fmt.Sprintf("zone 4–5 — (last week %.0f)", *w.Metrics.Zones45.LastWeek)
	}
	strainPart := "strain avg —"
	if hasStrain {
		strainPart = fmt.Sprintf("strain avg %.1f", *w.Metrics.Strain.Value)
	}
	return fmt.Sprintf("Training this week: %s · %s · %s", sessionsPart, zonesPart, strainPart)
}

func formatWeekActivity(w *BriefWeek, rhr BriefTrend) string {
	hasSteps := w != nil && w.Metrics != nil && w.Metrics.Steps.Value != nil
	hasStepsLast := w != nil && w.Metrics != nil && w.Metrics.Steps.LastWeek != nil
	hasRHR := rhr.BriefTrendValues != nil && rhr.Mean7 != nil
	if !hasSteps && !hasStepsLast && !hasRHR {
		return ""
	}
	stepsPart := "steps —"
	switch {
	case hasSteps && hasStepsLast:
		stepsPart = fmt.Sprintf("%s steps (last week %s)", formatThousands(int(math.Round(*w.Metrics.Steps.Value))), formatThousands(int(math.Round(*w.Metrics.Steps.LastWeek))))
	case hasSteps:
		stepsPart = fmt.Sprintf("%s steps (last week —)", formatThousands(int(math.Round(*w.Metrics.Steps.Value))))
	case hasStepsLast:
		stepsPart = fmt.Sprintf("steps — (last week %s)", formatThousands(int(math.Round(*w.Metrics.Steps.LastWeek))))
	}
	rhrPart := formatTrendMetric("resting HR", " bpm", "", rhr)
	return fmt.Sprintf("Activity this week: %s · %s", stepsPart, rhrPart)
}

func formatWeekTomorrow(b Brief, stale bool) string {
	switch {
	case stale:
		return "Tomorrow: sync first — data may be old."
	case len(b.Adverse) > 0:
		return "Tomorrow: ease — overnight vitals outside your usual range."
	case b.Trend.Recovery.Direction != nil && *b.Trend.Recovery.Direction == "below" &&
		b.Trend.HRV.Direction != nil && *b.Trend.HRV.Direction == "below":
		return "Tomorrow: ease — recovery and HRV trending down."
	}
	var call string
	switch b.Target.Intent {
	case "restore":
		call = "ease"
	case "maintain":
		call = "hold"
	case "overreach":
		call = "push"
	}
	if call == "" || b.Recovery.Band == nil || *b.Recovery.Band == "" {
		return "Tomorrow: hold — not enough data yet."
	}
	hardDir := "level"
	if b.Week != nil && b.Week.Metrics != nil && b.Week.Metrics.Zones45.Change != nil {
		if *b.Week.Metrics.Zones45.Change > 0 {
			hardDir = "up"
		} else if *b.Week.Metrics.Zones45.Change < 0 {
			hardDir = "down"
		}
	}
	return fmt.Sprintf("Tomorrow: %s — recovery %s, hard minutes %s on last week.", call, *b.Recovery.Band, hardDir)
}

func formatThousands(n int) string {
	neg := n < 0
	if neg {
		n = -n
	}
	s := strconv.Itoa(n)
	if len(s) <= 3 {
		if neg {
			return "-" + s
		}
		return s
	}
	var sb strings.Builder
	if neg {
		sb.WriteByte('-')
	}
	rem := len(s) % 3
	if rem > 0 {
		sb.WriteString(s[:rem])
		if len(s) > rem {
			sb.WriteByte(',')
		}
	}
	for i := rem; i < len(s); i += 3 {
		if i > rem {
			sb.WriteByte(',')
		}
		sb.WriteString(s[i : i+3])
	}
	return sb.String()
}
