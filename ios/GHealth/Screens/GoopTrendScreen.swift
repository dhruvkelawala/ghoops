import SwiftUI
import GHealthCore

struct GoopTrendScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var metric: TrendMetricKey
    @State private var window: TrendWindow
    @State private var rows: [DayRow]?
    @State private var prior: Double?
    @State private var failed = false
    @State private var retry = 0
    let root: Bool
    init(metric: TrendMetricKey = .recovery, end: String, root: Bool = false) {
        _metric = State(initialValue: metric)
        _window = State(initialValue: TrendWindow(end: end))
        self.root = root
    }
    var body: some View {
        let stats = rows.map { window.summary(rows: $0, metric: metric, comparison: comparisonConstants) }
        let comparison = GoopComparisonReference(mean: prior, band: model.cached?.snapshot.day.comparison?.metrics[metric.comparisonKey], constants: comparisonConstants)
        ScrollView {
            VStack(spacing: 0) {
                GoopDetailHeader(title: root ? "TRENDS" : "TREND VIEW", back: root ? nil : { dismiss() })
                if root { WeekReviewCard().padding(.top, 14).padding(.horizontal, 16) }
                GoopMetricPicker(metric: $metric).padding(.top, 14).padding(.horizontal, 16)
                summary(mean: stats?.mean, comparison: comparison).padding(.top, 22).padding(.horizontal, 16)
                if let rows, let stats {
                    Text(Insights.trend(metric: metric, length: window.range.length, available: stats.available, average: stats.mean,
                                        range: typical, week: hrvWeek, comparison: comparisonConstants,
                                        priorDirection: currentHRVWeek ? nil : comparison.direction(for: stats.mean, metric: metric), omittedOpenDay: stats.omittedOpenDay))
                        .goop(.body).foregroundStyle(Goop.Color.bodyText).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 24).padding(.horizontal, 18)
                    if stats.available != 0 || stats.omittedOpenDay {
                        if typical != nil { GoopTypicalKey(trend: true).frame(maxWidth: .infinity, alignment: .trailing).padding(.top, 22).padding(.horizontal, 18).padding(.bottom, 6) }
                        GoopTrendChart(rows: rows, metric: metric, window: window, typical: typical, dimmed: model.valuesOpacity < 1, comparison: comparisonConstants, defaultDate: model.defaultDate).padding(.horizontal, 10).padding(.top, typical == nil ? 22 : 0)
                    } else { GoopPlaceholder(text: "No data in this range").frame(height: 294) }
                } else if failed {
                    VStack(spacing: 18) {
                        Text("Needs a connection to \(model.hostName.phrase)").goop(.bodyMid).foregroundStyle(Goop.Color.caution).frame(maxWidth: .infinity, minHeight: 120)
                        GoopButton(title: "TRY AGAIN") { retry += 1 }
                    }.padding(18).frame(minHeight: 294)
                } else { GoopLoading().frame(height: 294) }
                Color.clear.frame(height: 30)
            }
        }.contentMargins(.bottom, root ? 84 : 0, for: .scrollContent).goopInnerScene { Goop.Gradient.detailBackground.ignoresSafeArea() }.foregroundStyle(.white)
            .accessibilityElement(children: .contain).accessibilityIdentifier(root ? "trends-screen" : "trend-view-screen")
            .toolbarVisibility(.hidden, for: .navigationBar, .tabBar).background(InteractivePopEnabler())
            .task(id: "\(model.bundleRevision)-\(window.end)-\(window.range.rawValue)-\(metric.rawValue)-\(retry)") { await load() }
            .onChange(of: model.defaultDate) { _, date in if root { window.end = date } }
    }
    private var comparisonConstants: ComparisonConstants? { model.cached?.snapshot.day.scoreConstants?.comparison }

    private var currentHRVWeek: Bool {
        comparisonConstants != nil && metric == .hrv && window.range == .week && window.end == model.defaultDate
    }
    private var hrvWeek: String? {
        guard metric == .hrv, window.end == model.defaultDate,
              let day = model.cached?.snapshot.day, let days = day.scoreConstants?.hrvTrend?.days,
              window.range.length == days, let trend = day.vitals.hrvTrend else { return nil }
        return Insights.hrvWeek(position: trend.position, days: days)
    }
    private var typical: ClosedRange<Double>? {
        guard window.end == model.defaultDate, let vitals = model.cached?.snapshot.day.vitals, let vital = metric.vital(in: vitals), let low = vital.rangeLow, let high = vital.rangeHigh, low <= high else { return nil }
        return low...high
    }
    /// AVERAGE beside the range controls when both fit; stacked, controls below, when they don't (trends-year-spec.md §3.1).
    @ViewBuilder private func summary(mean: Double?, comparison: GoopComparisonReference) -> some View {
        let average = GoopAverage(metric: metric, mean: mean, comparison: comparison, range: window.range, dimmed: model.valuesOpacity < 1)
        let stacked = VStack(alignment: .leading, spacing: 18) {
            average.frame(maxWidth: .infinity, alignment: .leading)
            rangeControls
        }
        if typeSize.isAccessibilitySize {
            stacked
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 10) {
                    average.fixedSize(horizontal: true, vertical: false).frame(maxWidth: .infinity, alignment: .leading)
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
    @MainActor private func load() async {
        rows = nil; prior = nil; failed = false
        guard let store = model.trendStore else { failed = true; return }
        let requested = window, key = metric
        do {
            let current = try await store.rows(from: requested.start, to: requested.end, oldest: model.oldestDate)
            try Task.checkCancellation()
            rows = current
        } catch {
            if Task.isCancelled { return }
            failed = true
            return
        }
        guard let previous = try? await store.rows(from: requested.prior.start, to: requested.prior.end, oldest: model.oldestDate), !Task.isCancelled else { return }
        prior = requested.prior.summary(rows: previous, metric: key, comparison: comparisonConstants).mean
    }
}
