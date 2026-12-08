import SwiftUI
import GHealthCore

/// The Health tab's CARDIO FITNESS card (vo2max-spec §6.2). It pushes the Cardio Fitness screen.
struct GoopCardioFitnessCard: View {
    var vo2: VO2Max
    var constants: VO2Constants?
    var dimmed = false
    var action: () -> Void
    var body: some View {
        let text = VO2Text(vo2, constants: constants)
        VStack(alignment: .leading, spacing: 0) {
            Button(action: action) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("CARDIO FITNESS").goop(.labelCard)
                        Spacer(minLength: 8)
                        GoopSymbol(name: "chevron.right", size: 12, color: Goop.Color.textSoft)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(text.value).goop(.valueStat).foregroundStyle(vo2.value == nil ? Goop.Color.text2 : Goop.Color.text1)
                        if vo2.value != nil {
                            Text(TrendMetricKey.vo2Max.unit).goop(.unit).foregroundStyle(Goop.Color.textSoft)
                            Spacer(minLength: 8)
                            if let source = text.sourceLabel { Text(source).goop(.rowNote).foregroundStyle(Goop.Color.text2) }
                        }
                    }.padding(.top, 14).opacity(dimmed ? Goop.Opacity.stale : 1)
                    if let level = text.level { Text(level.label).goop(.labelSmall).padding(.top, 6) }
                    if vo2.value != nil, let scale = text.scale {
                        GoopLevelScale(scale: scale, current: text.levelIndex, identifier: "vo2-card-scale").padding(.top, 16)
                    }
                    if !text.opensProfile, let note = text.cardNote {
                        Text(note).goop(.bodySmall).foregroundStyle(Goop.Color.text2).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
                            .accessibilityIdentifier("vo2-card-note")
                    }
                    if let progress = text.restingProgress {
                        GoopCountBar(fill: .segments(total: progress.needed, filled: progress.days), color: Goop.Color.trendLine).padding(.top, 10)
                        Text("\(progress.days) of \(progress.needed) days so far").goop(.bodySmall).foregroundStyle(Goop.Color.text2).padding(.top, 8)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 16)
                    .padding(.bottom, text.opensProfile ? 0 : 16)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityElement(children: .ignore).accessibilityLabel(text.spoken).accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("cardio-fitness-card")
            // The nudge is its own button beside the card's, so a tap opens PROFILE instead of Cardio Fitness (§10.4).
            if text.opensProfile, let note = text.cardNote {
                GoopProfileNudge(text: note, identifier: "vo2-card-note") {
                    Text(note).goop(.bodySmall).foregroundStyle(Goop.Color.text2)
                }.padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 16)
            }
        }.background { GoopCardGround(kind: .card, radius: Goop.Metric.radiusCard) }
    }
}

/// "Set it in More, Profile.": a tap opens the PROFILE sheet that More opens (vo2max-spec §10.4).
/// From a host without `status.profile` there is no sheet, so the text stays plain.
struct GoopProfileNudge<Label: View>: View {
    @Environment(AppModel.self) private var model
    var text: String
    var identifier: String
    @ViewBuilder var label: () -> Label
    var body: some View {
        if model.profile != nil {
            Button { model.profilePresented = true } label: {
                label().fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel(text).accessibilityHint("Opens Profile").accessibilityIdentifier(identifier)
        } else {
            label().fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier(identifier)
        }
    }
}

/// Cardio Fitness: the VO2 max value and level, the Trends chart with the level shaded, the gap and all levels (vo2max-spec §6.3, §10.1).
struct GoopCardioFitnessScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let end: String
    @State private var window: TrendWindow
    @State private var rows: [DayRow]?
    @State private var failed = false
    @State private var retry = 0
    @State private var info = false
    /// Opens on W, as Trends draws a week (§10.1).
    init(end: String) {
        self.end = end
        _window = State(initialValue: TrendWindow(range: .week, end: end))
    }
    private var day: Day? {
        if case .loaded(let bundle) = model.bundles[end] { return bundle.day }
        return nil
    }
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                GoopDetailHeader(title: "CARDIO FITNESS", back: { dismiss() }, trailing: .info { info = true })
                if let day { content(day) }
                else if case .failed = model.bundles[end] { GoopPlaceholder(text: "Needs a connection to \(model.hostName.phrase)").frame(minHeight: 294) }
                else { GoopLoading().frame(minHeight: 294) }
                Color.clear.frame(height: 30)
            }
        }.goopInnerScene { Goop.Gradient.detailBackground.ignoresSafeArea() }.foregroundStyle(.white)
            .accessibilityElement(children: .contain).accessibilityIdentifier("cardio-fitness-screen")
            .toolbarVisibility(.hidden, for: .navigationBar, .tabBar).background(InteractivePopEnabler())
            .task(id: "\(model.bundleRevision)-\(end)") { await model.loadDay(end) }
            .task(id: "\(model.bundleRevision)-\(window.end)-\(window.range.rawValue)-\(retry)") { await load() }
            .sheet(isPresented: $info) {
                if let day { CardioFitnessInfo(day: day) }
                else { GoopSheet(title: "VO2 MAX") { GoopPlaceholder(text: "Needs a connection to \(model.hostName.phrase)") } }
            }
    }

    @ViewBuilder private func content(_ day: Day) -> some View {
        let text = VO2Text(day.vo2Max, constants: day.scoreConstants?.vo2Max)
        summary(text, vo2: day.vo2Max).padding(.top, 22).padding(.horizontal, 16)
        if day.vo2Max.value == nil {
            missingCard(text, vo2: day.vo2Max).padding(.horizontal, 16).padding(.top, 24)
        } else if let sentence = text.sentence {
            if text.opensProfile {
                GoopProfileNudge(text: sentence, identifier: "vo2-sentence") {
                    Text(sentence).goop(.body).foregroundStyle(Goop.Color.bodyText)
                }.padding(.top, 24).padding(.horizontal, 18)
            } else {
                Text(sentence).goop(.body).foregroundStyle(Goop.Color.bodyText).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 24).padding(.horizontal, 18).accessibilityIdentifier("vo2-sentence")
            }
        }
        chart(text)
        if let title = text.reachTitle { reachCard(title, text: text).padding(.horizontal, 16).padding(.top, 12) }
        if let scale = text.scale {
            GoopCard {
                Text("ALL LEVELS").goop(.labelCard).accessibilityAddTraits(.isHeader)
                GoopLevelHeader(scale: scale).padding(.top, 16)
                GoopLevelScale(scale: scale, current: text.levelIndex, identifier: "vo2-levels-scale").padding(.top, 6)
                if let source = text.levelsSource { GoopFootnote(text: source).padding(.top, 14) }
            }.padding(.horizontal, 16).padding(.top, 12)
        }
        VStack(spacing: 12) {
            infoRow("HOW IT'S ESTIMATED", identifier: "vo2-how-estimated")
            infoRow("WHEN FITBIT SENDS ONE", identifier: "vo2-when-fitbit")
        }.padding(.horizontal, 16).padding(.top, 30)
    }

    /// The level (or LATEST), the value and its source, beside the range controls when both fit, as Trends lays out AVERAGE.
    @ViewBuilder private func summary(_ text: VO2Text, vo2: VO2Max) -> some View {
        let latest = VStack(alignment: .leading, spacing: 0) {
            Text(text.summaryLabel).goop(.labelSmall).foregroundStyle(text.level == nil ? Goop.Color.iconMuted : Goop.Color.text1)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(text.value).goop(.valueAverage).foregroundStyle(vo2.value == nil ? Goop.Color.text2 : Goop.Color.text1)
                if vo2.value != nil { Text(TrendMetricKey.vo2Max.unit).goop(.unitLarge).foregroundStyle(Goop.Color.textSoft) }
            }.padding(.top, 4).opacity(model.valuesOpacity < 1 ? Goop.Opacity.stale : 1)
            if let source = text.sourceLabel { GoopChip(text: source, direction: nil, metric: .vo2Max).padding(.top, 8).accessibilityIdentifier("vo2-source") }
        }.accessibilityElement(children: .combine).accessibilityIdentifier("vo2-summary")
        let stacked = VStack(alignment: .leading, spacing: 18) {
            latest.frame(maxWidth: .infinity, alignment: .leading)
            rangeControls
        }
        if typeSize.isAccessibilitySize {
            stacked
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 10) {
                    latest.fixedSize(horizontal: true, vertical: false).frame(maxWidth: .infinity, alignment: .leading)
                    rangeControls
                }
                stacked
            }
        }
    }
    private var rangeControls: some View {
        VStack(alignment: .trailing, spacing: 20) {
            GoopRangeSelector(range: $window.range)
            GoopRangeNavigation(window: window, oldestDate: model.oldestDate, defaultDate: model.defaultDate, previous: { window = window.prior }, next: { window = window.next(defaultDate: model.defaultDate) })
        }
    }

    /// The Trends chart, unchanged, with today's level shaded and named in the key (§6.1).
    @ViewBuilder private func chart(_ text: VO2Text) -> some View {
        if let rows {
            let start = window.start, last = window.end
            if rows.contains(where: { $0.date >= start && $0.date <= last && $0.vo2Max != nil }) {
                let band = text.band
                if let level = text.level, band != nil {
                    GoopTypicalKey(trend: true, label: level.label).frame(maxWidth: .infinity, alignment: .trailing).padding(.top, 22).padding(.horizontal, 18).padding(.bottom, 6)
                }
                GoopTrendChart(rows: rows, metric: .vo2Max, window: window, typical: nil, band: band, dimmed: model.valuesOpacity < 1,
                               comparison: model.cached?.snapshot.day.scoreConstants?.comparison, defaultDate: model.defaultDate)
                    .padding(.horizontal, 10).padding(.top, band == nil ? 22 : 0)
            } else { GoopPlaceholder(text: "No estimate in this range").frame(height: 294) }
        } else if failed {
            VStack(spacing: 18) {
                Text("Needs a connection to \(model.hostName.phrase)").goop(.bodyMid).foregroundStyle(Goop.Color.caution).frame(maxWidth: .infinity, minHeight: 120)
                GoopButton(title: "TRY AGAIN") { retry += 1 }
            }.padding(18).frame(minHeight: 294)
        } else { GoopLoading().frame(height: 294) }
    }

    private func reachCard(_ title: String, text: VO2Text) -> some View {
        let lines = text.suggestion
        return GoopCard {
            Text(title).goop(.labelCard).accessibilityAddTraits(.isHeader)
            if let gap = text.gap {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(gap).goop(.valueRow)
                    Text("\(TrendMetricKey.vo2Max.unit) more").goop(.unit).foregroundStyle(Goop.Color.textSoft)
                }.padding(.top, 14).accessibilityElement(children: .combine)
            }
            if let advice = lines.first {
                Text(advice).goop(.bodyMid).foregroundStyle(Goop.Color.legendText).fixedSize(horizontal: false, vertical: true).padding(.top, 12)
            }
            ForEach(Array(lines.dropFirst()), id: \.self) { line in GoopFootnote(text: line).padding(.top, 8) }
        }.accessibilityElement(children: .contain).accessibilityIdentifier("vo2-reach")
    }

    /// Not enough data (`vo2max-7`): the resting heart rate count, or what the maximum needs.
    @ViewBuilder private func missingCard(_ text: VO2Text, vo2: VO2Max) -> some View {
        switch vo2.reason {
        case .insufficientRestingHr:
            GoopCard {
                Text("RESTING HEART RATE").goop(.labelCard).accessibilityAddTraits(.isHeader)
                if let progress = text.restingProgress {
                    GoopCountBar(fill: .segments(total: progress.needed, filled: progress.days), color: Goop.Color.trendLine).padding(.top, 16)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(progress.days)").goop(.valueRow)
                        Text("of \(progress.needed) days").goop(.unit).foregroundStyle(Goop.Color.textSoft)
                    }.padding(.top, 12).accessibilityElement(children: .combine)
                }
                GoopFootnote(text: text.missingDetail).padding(.top, 10)
            }.accessibilityElement(children: .contain).accessibilityIdentifier("vo2-resting")
        case .maxHrUnknown:
            GoopCard {
                Text("MAXIMUM HEART RATE").goop(.labelCard).accessibilityAddTraits(.isHeader)
                GoopFootnote(text: text.missingDetail).padding(.top, 10)
            }.accessibilityElement(children: .contain).accessibilityIdentifier("vo2-max-missing")
        default: EmptyView()
        }
    }

    private func infoRow(_ title: String, identifier: String) -> some View {
        Button { info = true } label: { GoopRow(title, disclosure: .push) { EmptyView() } }
            .buttonStyle(.plain).accessibilityIdentifier(identifier)
    }

    @MainActor private func load() async {
        rows = nil; failed = false
        guard let store = model.trendStore else { failed = true; return }
        do {
            let current = try await store.rows(from: window.start, to: window.end, oldest: model.oldestDate)
            try Task.checkCancellation()
            rows = current
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}

/// How it's estimated (vo2max-spec §6.4): the breakdown, the typical error, the levels and Fitbit's value.
private struct CardioFitnessInfo: View {
    let day: Day
    var body: some View {
        let vo2 = day.vo2Max, constants = day.scoreConstants?.vo2Max
        let text = VO2Text(vo2, constants: constants)
        GoopSheet(title: "VO2 MAX") {
            VStack(spacing: 0) {
                GoopSheetSection(title: text.estimateTitle) {
                    VStack(alignment: .leading, spacing: 10) {
                        if let estimate = vo2.estimate {
                            Text("ghoops works out VO2 max from how high your heart rate can go and how low it rests.")
                            // The parts multiply rather than add, so the rows carry no swatch (§6.4).
                            GoopBreakdown {
                                GoopBreakdownRow(label: "Maximum heart rate", note: VO2Text.maxSource(estimate.maxHrSource), value: "\(estimate.maxHrBpm)", unit: "bpm", identifier: "vo2-max-hr")
                                GoopBreakdownRow(label: "Resting heart rate", note: text.restingNote, value: GoopFormat.number(estimate.restingHrBpm, decimals: estimate.restingHrBpm.rounded() == estimate.restingHrBpm ? 0 : 1), unit: "bpm", identifier: "vo2-resting-hr")
                                if let factor = constants?.factor {
                                    GoopBreakdownRow(label: "Factor", note: "Uth and others", value: GoopFormat.number(factor, decimals: 1), identifier: "vo2-factor")
                                }
                                GoopBreakdownRule(strong: true)
                                GoopBreakdownTotal(label: "ESTIMATE", spoken: "Estimate", value: TrendMetricKey.vo2Max.display(estimate.value), result: true, identifier: "vo2-estimate-total")
                            }
                        } else {
                            Text(text.missingDetail).accessibilityIdentifier("vo2-sheet-missing")
                        }
                    }
                }
                if let error = constants?.typicalError {
                    VStack(alignment: .leading, spacing: 10) {
                        GoopSheetRow(label: "Typical error", note: "Published for this method", value: "± " + GoopFormat.number(error, decimals: 1), unit: TrendMetricKey.vo2Max.unit)
                            .accessibilityIdentifier("vo2-typical-error")
                        GoopFootnote(text: "Estimates like this suit a slow trend and a rough level. A lab test is the only exact measure.")
                    }.padding(.top, 14)
                }
                if text.scale != nil || text.levelsNote != nil {
                    GoopSheetSection(title: "Levels") {
                        VStack(alignment: .leading, spacing: 12) {
                            if let scale = text.scale {
                                GoopLevelHeader(scale: scale)
                                GoopLevelScale(scale: scale, current: text.levelIndex, identifier: "vo2-sheet-scale").padding(.top, -8)
                                if let source = text.levelsSheetSource { GoopFootnote(text: source) }
                            } else if let note = text.levelsNote {
                                GoopFootnote(text: note).accessibilityIdentifier("vo2-sheet-levels-note")
                            }
                        }
                    }
                }
                GoopSheetSection(title: "When Fitbit sends one") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("If Google sends Fitbit's own VO2 max, ghoops shows that instead and labels it From Fitbit.")
                        GoopFinePrint(text: "Score version \(day.scoreVersion ?? "—")")
                    }
                }
            }
        }.accessibilityIdentifier("vo2-sheet")
    }
}
