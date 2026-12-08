import SwiftUI
import GHealthCore

/// WEEK IN REVIEW on the Trends root (week-review-spec.md §5.1 and §9, direction 3). It shows only the Mac's `week` body.
struct WeekReviewCard: View {
    @Environment(AppModel.self) private var model
    @State private var week: Week?
    @State private var failed = false
    @State private var hidden = false
    @State private var sheet = false
    @State private var retry = 0
    var body: some View {
        Group {
            if !hidden {
                Button { sheet = true } label: { card }.buttonStyle(.plain)
                    .accessibilityElement(children: .ignore).accessibilityLabel(spoken).accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("week-review-card")
                    .sheet(isPresented: $sheet, onDismiss: { if week == nil { retry += 1 } }) { WeekReviewSheet(thisWeek: week) }
            }
        }.task(id: "\(model.bundleRevision)-\(retry)") { await load() }
    }
    private var card: some View {
        GoopCard {
            HStack {
                Text("WEEK IN REVIEW").goop(.labelCard)
                Spacer(minLength: 8)
                GoopSymbol(name: "chevron.right", size: 12, color: Goop.Color.textSoft)
            }
            if let week {
                Group {
                    Text(WeekText.span(week)).goop(.bodySmall).foregroundStyle(Goop.Color.textSoft).padding(.top, 3)
                    GoopWeekHeadline(headline: WeekText.headline(week), spoken: WeekText.headlineSpoken(week), compact: true).padding(.top, 12)
                    GoopStatCells(cells: WeekText.Target.allCases.map { .init($0, week: week) }, leading: true).padding(.top, 8)
                }.opacity(model.valuesOpacity)
            } else if failed {
                Text("Needs a connection to \(model.hostName.phrase)").goop(.bodyMid).foregroundStyle(Goop.Color.caution).frame(maxWidth: .infinity, minHeight: 90)
            } else {
                GoopLoading().frame(maxWidth: .infinity).frame(height: 90)
            }
        }
    }
    private var spoken: String {
        if let week { return WeekText.cardSpoken(week) }
        return failed ? "Week in review. Needs a connection to \(model.hostName.phrase)" : "Week in review. Loading"
    }
    @MainActor private func load() async {
        failed = false
        guard let client = model.weekClient else { failed = true; return }
        do {
            let body = try await client.week(date: nil)
            try Task.checkCancellation()
            week = body
            hidden = false
        } catch ClientError.notFound {
            hidden = true
        } catch {
            if Task.isCancelled { return }
            week = nil
            failed = true
        }
    }
}

/// The sheet: THIS WEEK / LAST WEEK, the headline, four tiles, the VS strip and the footnote.
struct WeekReviewSheet: View {
    static let thisWeek = "THIS WEEK", lastWeek = "LAST WEEK"
    @Environment(AppModel.self) private var model
    @State private var selection = Self.thisWeek
    @State private var bodies: [String: Week] = [:]
    @State private var failed = false
    @State private var retry = 0
    init(thisWeek: Week?) {
        _bodies = State(initialValue: thisWeek.map { [Self.thisWeek: $0] } ?? [:])
    }
    var body: some View {
        GoopSheet(title: "WEEK IN REVIEW") {
            VStack(alignment: .leading, spacing: 0) {
                GoopRangeSelector(options: [Self.thisWeek, Self.lastWeek], selection: $selection, identifier: { $0 == Self.thisWeek ? "week-this" : "week-last" }, fullWidth: true)
                    .padding(.top, 4)
                if let week = bodies[selection] {
                    content(week)
                } else if failed {
                    VStack(spacing: 18) {
                        Text("Needs a connection to \(model.hostName.phrase)").goop(.bodyMid).foregroundStyle(Goop.Color.caution).frame(maxWidth: .infinity, minHeight: 120)
                        GoopButton(title: "TRY AGAIN", identifier: "week-retry") { retry += 1 }
                    }.padding(.top, 18)
                } else {
                    GoopLoading().frame(maxWidth: .infinity).frame(height: 300)
                }
            }
        }.accessibilityIdentifier("week-review-sheet")
            .task(id: "\(selection)-\(retry)") { await load() }
    }
    @ViewBuilder private func content(_ week: Week) -> some View {
        Text(WeekText.span(week)).goop(.bodyMid).foregroundStyle(Goop.Color.legendText).padding(.top, 12).accessibilityIdentifier("week-span")
        GoopWeekHeadline(headline: WeekText.headline(week), spoken: WeekText.headlineSpoken(week)).padding(.top, 16)
        VStack(spacing: 11) {
            GoopPair(spacing: 11) { GoopWeekTile(.sleep, week: week) } trailing: { GoopWeekTile(.activity, week: week) }
            GoopPair(spacing: 11) { GoopWeekTile(.strength, week: week) } trailing: {
                let workouts = WeekText.workouts(week)
                GoopWeekTile(label: "WORKOUTS", note: nil, value: workouts.value, unit: workouts.unit, footer: workouts.sports,
                             spoken: WeekText.workoutsSpoken(week), identifier: "week-tile-workouts")
            }
        }.padding(.top, 14)
        Text(WeekText.stripTitle(week)).goop(.labelCard).accessibilityAddTraits(.isHeader).padding(.top, 22)
        strip(week).padding(.top, 10)
        GoopFootnote(text: WeekText.footnote(host: model.hostName)).padding(.top, 18)
    }
    private func strip(_ week: Week) -> some View {
        let cells = WeekText.strip(week).map {
            GoopStatCells.Cell(label: $0.label, spoken: $0.name, value: $0.value, unit: $0.unit ?? "", compared: $0.compared, direction: $0.direction, metric: $0.metric, note: $0.comparedNote)
        }
        return VStack(spacing: 0) {
            GoopStatCells(cells: Array(cells.prefix(3)))
            GoopDivider(card: true).padding(.horizontal, 8).padding(.vertical, 6)
            GoopStatCells(cells: Array(cells.dropFirst(3)))
            if let note = WeekText.stripNote(week) {
                Text(note).goop(.rowNote).foregroundStyle(Goop.Color.text2).multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.top, 9)
                    .accessibilityIdentifier("week-strip-note")
            }
        }.padding(.vertical, 12).padding(.horizontal, 6)
            .background { GoopCardGround(kind: .card, radius: Goop.Metric.radiusCard) }
            .accessibilityElement(children: .contain).accessibilityIdentifier("week-strip")
    }
    @MainActor private func load() async {
        failed = false
        guard let client = model.weekClient else { failed = true; return }
        do {
            if bodies[Self.thisWeek] == nil { bodies[Self.thisWeek] = try await client.week(date: nil) }
            if selection == Self.lastWeek, bodies[Self.lastWeek] == nil, let from = bodies[Self.thisWeek]?.lastWeek.from {
                bodies[Self.lastWeek] = try await client.week(date: from)
            }
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}
