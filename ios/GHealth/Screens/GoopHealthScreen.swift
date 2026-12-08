import SwiftUI
import GHealthCore

struct GoopHealthScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                GoopDetailHeader(title: "HEALTH MONITOR")
                GoopDateControl(date: model.selectedDate, defaultDate: model.defaultDate, oldestDate: model.oldestDate) { model.selectedDate = $0 }.padding(.top, 4)
                GoopDayContent { bundle in content(bundle.day) }
            }
        }.contentMargins(.bottom, 84, for: .scrollContent).goopInnerScene { Goop.Gradient.homeBackground.ignoresSafeArea() }.foregroundStyle(.white)
            .accessibilityElement(children: .contain).accessibilityIdentifier("health-screen")
    }
    private func content(_ day: Day) -> some View {
        VStack(spacing: 0) {
            GoopHealthStatusCard(state: model.healthState(day), constants: day.scoreConstants).padding(.top, 22)
            ForEach(Array(day.healthFlags.enumerated()), id: \.offset) { _, flag in
                GoopBanner(text: flag.message, symbol: flag.severity == "attention" ? "heart" : "info.circle", symbolColor: flag.severity == "attention" ? Goop.Color.caution : Goop.Color.iconMuted)
                    .accessibilityIdentifier(flag.code).padding(.top, 12)
            }
            HStack(alignment: .firstTextBaseline) {
                Text("Vitals").goop(.heading).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                if model.selectedDate == model.defaultDate, let sync = model.cached?.snapshot.freshness.deviceLastSyncAt {
                    Text("Synced \(GoopFormat.time(sync))").goop(.bodySmall).foregroundStyle(Goop.Color.iconMuted)
                }
            }.padding(.horizontal, 4).padding(.top, 30)
            VStack(spacing: 11) {
                GoopPair(spacing: 11) { vital("respiratory_rate", .respiratoryRate, "Respiratory rate", day: day) } trailing: { vital("spo2", .spo2, "Blood oxygen", day: day) }
                if day.vitals.metrics.restingHr != nil {
                    // Like with like (resting-hr-row-spec §5.2): the two heart rates, then the two HRV tiles.
                    GoopPair(spacing: 11) { vital("non_rem_hr", .nonREMHR, "Non-REM heart rate", day: day) } trailing: { vital("resting_hr", .restingHR, "Resting heart rate", day: day) }
                    GoopPair(spacing: 11) { vital("hrv_rmssd", .hrv, "HRV", day: day) } trailing: { weeklyHRV(day) }
                    GoopPair(spacing: 11) { vital("skin_temp_deviation", .skinTemp, "Skin temp vs usual", day: day) } trailing: { emptySlot }
                } else {
                    GoopPair(spacing: 11) { vital("non_rem_hr", .nonREMHR, "Non-REM heart rate", day: day) } trailing: { vital("hrv_rmssd", .hrv, "HRV", day: day) }
                    GoopPair(spacing: 11) { vital("skin_temp_deviation", .skinTemp, "Skin temp vs usual", day: day) } trailing: { weeklyHRV(day) }
                }
            }.padding(.top, 12)
            GoopButton(title: "VIEW TRENDS", action: openHRVTrend).accessibilityIdentifier("view-trends").padding(.top, 14)
            Text("More Health Data").goop(.heading).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4).padding(.top, 30).padding(.bottom, 12).accessibilityAddTraits(.isHeader)
            GoopCardioFitnessCard(vo2: day.vo2Max, constants: day.scoreConstants?.vo2Max, dimmed: model.valuesOpacity < 1) {
                model.push(.cardioFitness(end: model.selectedDate))
            }
            extra("IRREGULAR RHYTHM") {
                Text(rhythm).goop(.bodySmall).foregroundStyle(Goop.Color.textSoft)
            }.padding(.top, 10)
            Text("ghoops shows estimates and your own ranges. It does not diagnose. Talk to a clinician about health concerns.").goop(.bodySmall).foregroundStyle(Goop.Color.text2).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 20)
        }.padding(.horizontal, 16).padding(.bottom, 30)
    }
    private func vital(_ key: String, _ metric: TrendMetricKey, _ title: String, day: Day) -> some View {
        GoopVitalTile(key: key, metric: metric, title: title, vital: metric.vital(in: day.vitals)!, attention: day.vitals.inAttention(key), constants: day.scoreConstants, dimmed: model.valuesOpacity < 1) {
            model.push(.trend(metric: metric, end: model.selectedDate))
        }
    }
    @ViewBuilder private func weeklyHRV(_ day: Day) -> some View {
        if let tile = GoopVitalTile(hrvTrend: day.vitals.hrvTrend, constants: day.scoreConstants,
                                   dimmed: model.valuesOpacity < 1, action: openHRVTrend) {
            tile
        } else {
            emptySlot
        }
    }
    /// Holds the grid's second column; at accessibility sizes the grid is one column and the slot takes no space.
    @ViewBuilder private var emptySlot: some View {
        if !typeSize.isAccessibilitySize { Color.clear }
    }
    private func openHRVTrend() {
        model.push(.trend(metric: .hrv, end: model.selectedDate))
    }
    private func extra<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(title).goop(.labelCard)
            Spacer(minLength: 0)
            content().multilineTextAlignment(.trailing)
        }.padding(16).frame(minHeight: 62).background { GoopCardGround(kind: .tile, radius: Goop.Metric.radiusTile) }
    }
    private var rhythm: String {
        guard let profile = model.cached?.snapshot.status.userResources.irnProfile else { return "Not set up in Fitbit" }
        return profile.status == "permission_missing" ? "Needs permission" : profile.enrolled == true ? "Enrolled" : "Not set up in Fitbit"
    }
}
