import SwiftUI
import GHealthCore

struct SleepScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var info = false
    @State private var selected: GoopStage?
    @State private var editing = false
    private var pending: Bool { model.sleepScores(on: model.selectedDate).contains("sleep") }
    private var updating: Bool { model.sleepScores(on: model.selectedDate, delayed: true).contains("sleep") }
    var body: some View {
        let plan: SleepPlan? = if case .loaded(let bundle) = model.bundles[model.selectedDate] { bundle.day.sleepPlan } else { nil }
        GoopDetailPage(identifier: "sleep-screen", info: { info = true }) { bundle in
            let sleep = bundle?.sleep
            let hasSleep = sleep?.asleepMinutes != nil
            let score = bundle?.day.sleep.performance
            if let notice = model.rollbacks.first(where: { model.rollbackTargets[$0.id]?.contains("sleep-\(model.selectedDate)") == true }) {
                GoopRollbackBanner(notice: notice).padding(.horizontal, 16).padding(.top, 12).accessibilityIdentifier("change-rollback-banner")
            }
            if model.pending.contains(where: { $0.state == .waiting && $0.targets.contains("sleep-\(model.selectedDate)") }) {
                GoopBanner(text: "Saved on your phone. It will be sent to \(model.hostName.phrase) when it can be reached.", symbol: "arrow.triangle.2.circlepath", tone: .strain).padding(.horizontal, 16).padding(.top, 12).accessibilityIdentifier("change-waiting-banner")
            }
            GoopDetailDial(score: .sleep, value: pending ? nil : score?.value.map(Double.init), secondary: updating ? "UPDATING" : nil, level: pending ? nil : SleepLevel(score?.band), fixture: model.isFixture, dimmed: model.valuesOpacity < 1).padding(.top, 16)
            GoopNotchedCard {
                if bundle != nil {
                    contributor(.sleepPerformance, title: "HOURS VS. NEEDED", value: hasSleep ? sleep?.sufficiency.value : nil, level: hasSleep ? SleepLevel(bundle?.day.sleep.sufficiency.band) : nil, day: bundle?.day)
                    GoopDivider()
                    contributor(.consistency, value: hasSleep ? sleep?.consistency.value : nil, level: hasSleep ? SleepLevel(bundle?.day.sleep.consistency.band) : nil, day: bundle?.day)
                    GoopDivider()
                    contributor(.efficiency, value: hasSleep ? sleep?.efficiencyPct : nil, level: hasSleep ? SleepLevel(bundle?.day.sleep.efficiencyBand) : nil, day: bundle?.day)
                    GoopLegend(sleep: true, windowDays: nil)
                } else { GoopDayPlaceholder().frame(minHeight: 221) }
            }.padding(.horizontal, 16).padding(.top, 26)
            if let sleep {
                GoopInsightCard(text: Insights.sleep(sleep, pending: pending, host: model.hostName), actionTitle: "DIVE INTO MY SLEEP") { info = true }.padding(.horizontal, 16).padding(.top, 12)
                Text(model.selectedDate == model.defaultDate ? "Last Night's Sleep" : "Sleep").goop(.heading).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 30).padding(.bottom, 14).accessibilityAddTraits(.isHeader)
                sleepCard(sleep, day: bundle?.day).padding(.horizontal, 16)
                editEntry(sleep).padding(.horizontal, 16).padding(.top, 12)
                GoopNeedCard(pending: pending, updating: updating, sleep: sleep, reference: model.comparison(for: "sleep_sufficiency", day: bundle?.day), dimmed: model.valuesOpacity < 1) { info = true }.padding(.horizontal, 16).padding(.top, 12)
            } else {
                GoopCard { GoopDayPlaceholder() }.padding(.horizontal, 16).padding(.top, 12)
                Text("Sleep").goop(.heading).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 30).padding(.bottom, 14).accessibilityAddTraits(.isHeader)
                GoopCard(padding: 14, bottomPadding: 6) { GoopDayPlaceholder().frame(minHeight: 246) }.padding(.horizontal, 16)
                GoopCard { GoopDayPlaceholder() }.padding(.horizontal, 16).padding(.top, 12)
            }
            if let plan { GoopTonightCard(pending: pending, updating: updating, plan: plan, dimmed: model.valuesOpacity < 1) { info = true }.padding(.horizontal, 16).padding(.top, 12) }
        }.task {
            #if DEBUG
            if model.sleepEditFixture == "open" { editing = true }
            #endif
        }.sheet(isPresented: $editing) {
            if case .loaded(let bundle) = model.bundles[model.selectedDate], let draft = SleepEditDraft(sleep: bundle.sleep, limits: model.editLimits, now: model.now) { SleepEditSheet(draft: draft) }
        }.onChange(of: model.selectedDate) { selected = nil }
            .sheet(isPresented: $info) {
                if case .loaded(let bundle) = model.bundles[model.selectedDate] {
                    SleepInfo(sleep: bundle.sleep, plan: plan, oxygen: bundle.day.vitals.metrics.spo2, latest: model.selectedDate == model.defaultDate, pending: pending)
                }
                else { GoopSheet(title: "SLEEP") { GoopPlaceholder(text: "Needs a connection to \(model.hostName.phrase)") } }
            }
    }
    private func contributor(_ metric: TrendMetricKey, title: String? = nil, value: Int?, level: SleepLevel?, day: Day?) -> some View {
        let waiting = pending && metric != .efficiency
        return GoopMetricRow(metric: metric, title: title, value: waiting ? nil : value.map(Double.init), windowDays: day?.comparison?.windowDays, level: waiting ? nil : level, sleep: true, status: waiting && updating ? "UPDATING" : nil, dimmed: model.valuesOpacity < 1) { model.push(.trend(metric: metric, end: model.selectedDate)) }
    }
    private func editEntry(_ sleep: Sleep) -> some View {
        VStack(spacing: 0) {
            if !model.lockedWorkouts.contains("sleep-\(sleep.date)") {
                if sleep.session?.editRange != nil {
                    GoopButton(title: "EDIT SLEEP", identifier: "sleep-edit-open") { editing = true }
                } else if model.editLimits?.sleepMinMinutes != nil, sleep.session != nil {
                    if let days = model.editLimits?.horizonDays, sleep.date < GoopFormat.addingDays(-(days - 1), to: model.defaultDate) {
                        GoopFootnote(text: days == 1 ? "Only last night's sleep can be edited." : "Only nights from the last \(days) days can be edited.").accessibilityIdentifier("sleep-edit-horizon")
                    } else if sleep.hypnogram?.segments.isEmpty != false {
                        GoopFootnote(text: "This night has no sleep stages from your band, so ghoops can't edit it.").accessibilityIdentifier("sleep-edit-no-stages")
                    }
                }
                if sleep.session?.edit != nil, let google = sleep.session?.google {
                    GoopFootnote(text: "Edited in ghoops. Google Health has \(GoopFormat.time(google.start)) to \(GoopFormat.time(google.end)).").padding(.top, 12).accessibilityIdentifier("sleep-edited-footnote")
                }
            }
        }
    }
    private func sleepCard(_ sleep: Sleep, day: Day?) -> some View {
        GoopCard(padding: 14, bottomPadding: 6) {
            if sleep.asleepMinutes == nil {
                GoopPlaceholder(text: sleep.performance.status == .pending ? "Waiting for last night's sleep" : "No sleep recorded for this night")
            } else {
                GoopSleepChart(sleep: sleep, selected: selected, dimmed: model.valuesOpacity < 1, restingHrBpm: sleep.sleepingHr?.restingHrBpm)
                GoopDivider(card: true).padding(.top, 12).padding(.bottom, 4)
                let footer = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout())
                footer {
                    GoopTypicalKey()
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    HStack {
                        Text("DURATION").goop(.labelSmall).foregroundStyle(Goop.Color.textSoft)
                        Text(GoopFormat.duration(sleep.timeInBedMinutes)).goop(.valueSmall).opacity(model.valuesOpacity)
                    }
                }.padding(.vertical, 8)
                ForEach(GoopStage.allCases.filter { $0 != .unstaged || (sleep.stages?.unstaged?.minutes ?? 0) > 0 }) { stage in
                    GoopStageRow(stage: stage, minutes: stage.data(sleep.stages)?.minutes, percent: stage.percent(sleep), typical: stage.typical(sleep.stageTypical), scale: scale(sleep), selected: selected == stage, dimmed: model.valuesOpacity < 1) { selected = selected == stage ? nil : stage }
                }
                GoopRestorativeRow(minutes: restorative(sleep), reference: model.comparison(for: TrendMetricKey.restorative.comparisonKey, day: day), dimmed: model.valuesOpacity < 1)
            }
        }
    }
    private func scale(_ sleep: Sleep) -> Double {
        let values = GoopStage.allCases.flatMap { stage in [stage.data(sleep.stages)?.minutes, stage.typical(sleep.stageTypical)?.highMinutes].compactMap { $0 } }
        return Double(max(1, values.max() ?? 1)) / 0.87
    }
    private func restorative(_ sleep: Sleep) -> Int? {
        guard let deep = sleep.stages?.deep.minutes, let rem = sleep.stages?.rem.minutes else { return nil }
        return deep + rem
    }
}

private struct SleepInfo: View {
    @Environment(AppModel.self) private var model
    let sleep: Sleep
    let plan: SleepPlan?
    let oxygen: VitalMetric
    let latest: Bool
    var pending = false
    @State private var goalPct = 100
    private var hasSleep: Bool { sleep.asleepMinutes != nil }
    var body: some View {
        GoopSheet(title: "SLEEP") {
            VStack(spacing: 0) {
                if pending {
                    GoopSheetSection(title: plan == nil ? "Need" : "Tonight") {
                        GoopFootnote(text: Insights.updating(plan == nil ? "Your sleep need" : "Tonight's plan", host: model.hostName)).accessibilityIdentifier("sleep-info-updating")
                    }
                } else if let plan { tonight(plan) } else {
                    GoopSheetSection(title: "Need") {
                        GoopBreakdown { need(total: sleep.need.totalMinutes, baseline: sleep.need.baselineMinutes, strain: sleep.need.previousCycleStrain == nil ? nil : sleep.need.strainExtraMinutes, debt: sleep.need.debtExtraMinutes, naps: sleep.need.napCreditMinutes, debtNightsUsed: sleep.need.debtNightsUsed) }
                    }
                }
                GoopSheetSection(title: latest ? "Last night" : "Night") { night }
                if let breathing = sleep.respiratoryRate {
                    GoopSheetSection(title: "Breathing rate") {
                        GoopStatCells(cells: [cell("FULL", "Full", breathing.fullBpm), cell("DEEP", "Deep", breathing.deepBpm), cell("LIGHT", "Light", breathing.lightBpm), cell("REM", "REM", breathing.remBpm)])
                    }
                }
                if let heartRate = sleep.sleepingHr, let text = SleepingHRText(heartRate) {
                    sleepingHeartRate(heartRate, text: text)
                }
                if oxygen.nightLow != nil || oxygen.nightHigh != nil { bloodOxygen }
                GoopSheetSection(title: "Overnight HRV") {
                    if let detail = sleep.hrvDetail { overnightHRV(detail) }
                    GoopOvernightHRV(points: sleep.overnightHrv)
                    if sleep.hrvDetail != nil {
                        GoopFootnote(text: "Entropy measures how irregular the gaps between heartbeats are. Higher goes with higher HRV. Google computes all three from your band.")
                    }
                }
                GoopSheetSection(title: "Naps") {
                    if sleep.naps.isEmpty { Text("No naps") }
                    VStack(spacing: 0) {
                        ForEach(Array(sleep.naps.enumerated()), id: \.offset) { _, nap in
                            GoopSheetRow(label: "\(GoopFormat.time(nap.start))–\(GoopFormat.time(nap.end))", note: "Asleep", value: GoopFormat.duration(nap.asleepMinutes))
                        }
                    }
                }
                GoopSheetSection(title: "How this works") { howItWorks }
            }
        }
    }

    private func sleepingHeartRate(_ heartRate: SleepingHR, text: SleepingHRText) -> some View {
        GoopSheetSection(title: "Sleeping heart rate") {
            if heartRate.status == .unknown("insufficient") {
                GoopPlaceholder(text: "Not enough heart rate recorded while asleep")
            } else if heartRate.status == .unavailable {
                GoopPlaceholder(text: "No sleep recorded for this night")
            } else {
                GoopStatCells(cells: [
                    .init(label: "AVERAGE", spoken: "Average sleeping heart rate", value: text.average, unit: "bpm"),
                    .init(label: "LOWEST", spoken: "Lowest sleeping heart rate", value: text.lowest, unit: "bpm"),
                    .init(label: "BELOW RESTING", spoken: "Time asleep below resting heart rate", value: text.belowResting, unit: "%")
                ])
                VStack(spacing: 0) {
                    GoopSheetRow(label: "Lowest point", note: text.timeAsleepAfterLowest, value: text.lowestTime)
                    GoopSheetRow(label: "Drop from daytime", note: text.daytimeAverage, value: text.dropFromDaytime, unit: "%")
                }
                if let note = text.footnote { GoopFootnote(text: note) }
            }
        }
    }

    private var bloodOxygen: some View {
        let decimals = TrendMetricKey.spo2.decimals
        return GoopSheetSection(title: "Blood oxygen") {
            GoopStatCells(cells: [
                .init(label: "AVERAGE", spoken: "Average blood oxygen", value: GoopFormat.number(oxygen.value, decimals: decimals), unit: "%"),
                .init(label: "LOW", spoken: "Lowest blood oxygen", value: GoopFormat.number(oxygen.nightLow, decimals: decimals), unit: "%"),
                .init(label: "HIGH", spoken: "Highest blood oxygen", value: GoopFormat.number(oxygen.nightHigh, decimals: decimals), unit: "%")
            ])
            GoopFootnote(text: "Blood oxygen comes from your band and is an estimate. Low and high are the night's range, from Google.")
        }
    }

    private func overnightHRV(_ detail: HRVDetail) -> some View {
        GoopStatCells(cells: [
            .init(label: "AVERAGE", spoken: "Average HRV", value: GoopFormat.number(detail.averageMs), unit: "ms"),
            .init(label: "DEEP SLEEP", spoken: "Deep sleep HRV", value: GoopFormat.number(detail.deepSleepMs), unit: "ms"),
            .init(label: "ENTROPY", spoken: "Entropy", value: GoopFormat.number(detail.entropy, decimals: 1), unit: "")
        ])
    }

    @ViewBuilder private func tonight(_ plan: SleepPlan) -> some View {
        if plan.status == .ok, let goal = plan.goals.first(where: { $0.pct == goalPct }) ?? plan.goals.first {
            GoopSheetSection(title: "Tonight", trailing: {
                GoopRangeSelector(options: plan.goals.map { "\($0.pct)%" }, selection: Binding(get: { "\(goalPct)%" }, set: { goalPct = Int($0.dropLast()) ?? 100 }), identifier: { "plan-goal-\($0.dropLast())" }, numeric: true)
            }) {
                VStack(alignment: .leading, spacing: 0) {
                    GoopWindowBar(start: goal.bedtime, startLabel: "BED BY", end: plan.wakeTarget, endLabel: SleepPlanText.wakeLabel(plan),
                                  value: GoopFormat.duration(goal.inBedMinutes), unit: "IN BED", fill: Goop.Color.sleep, ink: Goop.Color.backgroundHomeBase,
                                  accessibility: "Bed by \(GoopFormat.time(goal.bedtime)), wake at \(GoopFormat.time(plan.wakeTarget)), \(GoopSpeech.duration(goal.inBedMinutes)) in bed")
                        .accessibilityIdentifier("plan-window")
                    GoopBreakdown {
                        need(total: plan.needMinutes, baseline: plan.needParts.baselineMinutes, strain: plan.needParts.cycleStrain == nil ? nil : plan.needParts.strainExtraMinutes, debt: plan.needParts.debtExtraMinutes, naps: plan.needParts.napCreditMinutes, debtNightsUsed: plan.needParts.debtNightsUsed)
                        GoopBreakdownRule()
                        GoopBreakdownRow(label: "\(goal.pct)% of need", value: GoopFormat.duration(SleepPlanText.asleepMinutes(plan, goal: goal)), identifier: "plan-asleep")
                        GoopBreakdownRow(label: "Usual time awake in bed", note: SleepPlanText.awakeNote(plan), value: "+" + GoopFormat.duration(SleepPlanText.awakeMinutes(plan, goal: goal)), identifier: "plan-awake")
                        GoopBreakdownRule(strong: true)
                        GoopBreakdownTotal(label: "TIME IN BED", spoken: "Time in bed", value: GoopFormat.duration(goal.inBedMinutes), result: true, identifier: "plan-in-bed")
                    }.padding(.top, 16)
                    GoopFootnote(text: SleepPlanText.footnote(plan, host: model.hostName)).padding(.top, 10)
                }
            }
        } else {
            GoopSheetSection(title: "Tonight") {
                VStack(alignment: .leading, spacing: 10) {
                    GoopBreakdown { need(total: plan.needMinutes, baseline: plan.needParts.baselineMinutes, strain: plan.needParts.cycleStrain == nil ? nil : plan.needParts.strainExtraMinutes, debt: plan.needParts.debtExtraMinutes, naps: plan.needParts.napCreditMinutes, debtNightsUsed: plan.needParts.debtNightsUsed) }
                    GoopFootnote(text: SleepPlanText.unavailable(plan))
                }
            }
        }
    }

    @ViewBuilder private func need(total: Int, baseline: Int, strain: Int?, debt: Int, naps: Int, debtNightsUsed: Int) -> some View {
        GoopBreakdownTotal(label: "SLEEP NEEDED", spoken: "Sleep needed", value: GoopFormat.duration(total), identifier: "need-total")
        GoopNeedBar(baseline: baseline, strain: strain ?? 0, debt: debt, naps: naps, scale: Double(max(1, baseline + (strain ?? 0) + debt))).padding(.top, 10).padding(.bottom, 6)
        GoopNeedParts(baseline: baseline, strain: strain, debt: debt, naps: naps, debtNightsUsed: debtNightsUsed)
    }

    private var night: some View {
        VStack(alignment: .leading, spacing: 0) {
            if sleep.bedtime != nil || sleep.wakeTime != nil {
                GoopWindowBar(start: sleep.bedtime, startLabel: "BEDTIME", end: sleep.wakeTime, endLabel: "WAKE",
                              value: GoopFormat.duration(sleep.timeInBedMinutes), unit: "IN BED", fill: Goop.Color.sleep, ink: Goop.Color.backgroundHomeBase,
                              accessibility: "Bedtime \(GoopFormat.time(sleep.bedtime)), wake \(GoopFormat.time(sleep.wakeTime)), \(GoopSpeech.duration(sleep.timeInBedMinutes)) in bed")
                    .accessibilityIdentifier("night-window").padding(.bottom, 8)
            }
            GoopSheetRow(label: "Hours of sleep", note: unstagedNote, value: GoopFormat.duration(sleep.asleepMinutes))
            GoopSheetRow(label: "Sleep needed", value: pending ? "—" : GoopFormat.duration(sleep.need.totalMinutes))
            GoopSheetRow(label: "Efficiency", value: GoopFormat.percent(sleep.efficiencyPct.map(Double.init)))
            GoopSheetRow(label: "Fell asleep in", value: sleep.minutesToFallAsleep.map(String.init) ?? "—", unit: "min")
            GoopSheetRow(label: "Disturbances", note: sleep.disturbances.map { "\($0.awakeSegments) awake · \($0.shortAwakenings) short" }, value: sleep.disturbances.map { String($0.total) } ?? "—")
        }
    }

    private var unstagedNote: String? {
        guard let minutes = sleep.stages?.unstaged?.minutes, minutes > 0 else { return nil }
        return "Includes \(GoopFormat.duration(minutes)) without stages"
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 12) {
            compositeBreakdown(SleepScore.breakdown(sleep, pending: pending))
            GoopLevelHeader(scale: .hours(sleep.scoreConstants))
            let scored = hasSleep && !pending
            scale("Sleep performance", scored ? sleep.performance.value : nil, .hours(sleep.scoreConstants), band: scored ? sleep.performance.band : nil, identifier: "scale-sleep-performance")
            scale("Hours vs. needed", scored ? sleep.sufficiency.value : nil, .hours(sleep.scoreConstants), band: scored ? sleep.sufficiency.band : nil, identifier: "scale-hours")
            scale("Consistency", scored ? sleep.consistency.value : nil, .consistency(sleep.scoreConstants), band: scored ? sleep.consistency.band : nil, identifier: "scale-consistency")
            scale("Efficiency", hasSleep ? sleep.efficiencyPct : nil, .efficiency(sleep.scoreConstants), band: hasSleep ? sleep.efficiencyBand : nil, identifier: "scale-efficiency")
            GoopFootnote(text: "Awake % is a share of time in bed; the other stages are shares of time asleep. " + EngineText.typicalNote(sleep.stageTypical))
            GoopFootnote(text: "Sleep stages come from your band and are estimates.")
            switch sleep.scoreConstants?.sleep.unstagedCountsAs {
            case "asleep": GoopFootnote(text: "Time with no sleep stages at the start or end of a night counts as sleep. It shows as unstaged.")
            case "awake": GoopFootnote(text: "Time in a night with no sleep stages counts as awake.")
            default: EmptyView()
            }
            GoopFootnote.recalculation
            GoopFinePrint(text: "Score version \(sleep.scoreVersion ?? "—")")
        }
    }

    @ViewBuilder private func compositeBreakdown(_ breakdown: SleepScore.Breakdown) -> some View {
        Text("Sleep Performance blends hours vs. needed, consistency and efficiency.")
        GoopBreakdown {
            ForEach(breakdown.lines, id: \.label) { line in
                GoopBreakdownRow(label: line.label, note: line.note, value: line.value)
            }
            GoopBreakdownRule(strong: true)
            GoopBreakdownTotal(label: "SLEEP PERFORMANCE", spoken: "Sleep performance", value: breakdown.total, result: true, identifier: "sleep-performance-total")
        }
        if let rule = breakdown.rule { GoopFootnote(text: rule) }
    }

    private func scale(_ title: String, _ value: Int?, _ scale: LevelScale, band: Band3?, identifier: String) -> some View {
        GoopLevelScale(title: title, value: value.map { "\($0)%" }, scale: scale, current: LevelScale.index(band), identifier: identifier)
    }

    private func cell(_ label: String, _ spoken: String, _ value: Double?) -> GoopStatCells.Cell {
        GoopStatCells.Cell(label: label, spoken: spoken + " breathing rate", value: value.map { GoopFormat.number($0, decimals: 1) } ?? "—", unit: "rpm")
    }
}

private struct GoopOvernightHRV: View {
    let points: [HRVPoint]
    @Environment(\.goopInnerCard) private var innerCard
    private let gutter: CGFloat = 24
    private let rightInset: CGFloat = 4

    var body: some View {
        let sorted = points.sorted { $0.t < $1.t }
        let values = sorted.map(\.rmssdMs)
        if let first = sorted.first, let last = sorted.last, let low = values.min(), let high = values.max() {
            VStack(spacing: 4) {
                Canvas { context, size in
                    let duration = max(1, last.t.timeIntervalSince(first.t))
                    let width = max(0, size.width - gutter - rightInset)
                    func y(_ value: Double) -> CGFloat {
                        guard high > low else { return size.height / 2 }
                        return size.height - 8 - (value - low) / (high - low) * (size.height - 16)
                    }
                    for index in 0..<4 {
                        let gridY = CGFloat(index) * size.height / 3
                        GoopPlot.line(context: context, from: CGPoint(x: gutter, y: gridY), to: CGPoint(x: size.width, y: gridY), color: GoopInnerFills(innerCard).grid(Goop.Color.plotGrid))
                    }
                    GoopPlot.text(GoopFormat.number(high), context: context, x: 0, y: y(high), size: 11, color: Goop.Color.iconMuted, anchor: .leading)
                    if low < high {
                        GoopPlot.text(GoopFormat.number(low), context: context, x: 0, y: y(low), size: 11, color: Goop.Color.iconMuted, anchor: .leading)
                    }
                    let marks = sorted.map { CGPoint(x: gutter + $0.t.timeIntervalSince(first.t) / duration * width, y: y($0.rmssdMs)) }
                    context.stroke(GoopPlot.path(marks), with: .color(Goop.Color.trendLine), lineWidth: 1.6)
                    for mark in marks {
                        let circle = Path(ellipseIn: CGRect(x: mark.x - 3, y: mark.y - 3, width: 6, height: 6))
                        context.fill(circle, with: .color(Goop.Color.dotHole))
                        context.stroke(circle, with: .color(Goop.Color.trendLine), lineWidth: 1.8)
                    }
                }.frame(height: 120)
                HStack {
                    Text(GoopFormat.time(first.t))
                    Spacer()
                    if first.t != last.t { Text(GoopFormat.time(last.t)) }
                }.goop(.axisTime).foregroundStyle(Goop.Color.text1)
                    .padding(.leading, gutter).padding(.trailing, rightInset)
            }.accessibilityChartDescriptor(ChartAccessibility(title: "Overnight HRV", xTitle: "Time", unit: "ms", categories: sorted.map { GoopFormat.time($0.t) }, series: [.init(name: "HRV", continuous: true, values: sorted.map { (GoopFormat.time($0.t), $0.rmssdMs) })]))
        } else {
            GoopPlaceholder(text: "No overnight HRV recorded")
        }
    }
}
