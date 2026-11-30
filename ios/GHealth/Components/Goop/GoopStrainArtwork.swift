import SwiftUI
import GHealthCore

/// The Strain week that Strain contours draws: the seven days up to `date`, with rows the snapshot lacks fetched once.
struct GoopStrainWeek {
    struct HistoryRequest: Hashable {
        let revision: UUID
        let start: String
        let end: String
    }

    typealias Fetched = (request: HistoryRequest, rows: [DayRow])

    let request: HistoryRequest
    let values: [Double?]
    let missingRows: Bool

    @MainActor init(model: AppModel, date: String, fetched: Fetched?) {
        let week = TrendWindow(end: date)
        let days = GoopFormat.dates(from: week.start, to: date)
        request = HistoryRequest(revision: model.bundleRevision, start: max(week.start, model.oldestDate ?? week.start), end: date)
        let seedRows = model.cached?.snapshot.days.days ?? []
        let rows = seedRows + (fetched?.request == request ? fetched?.rows ?? [] : [])
        let byDate = Dictionary(rows.map { ($0.date, $0) }, uniquingKeysWith: { _, latest in latest })
        values = days.map { day -> Double? in
            guard model.valuesOpacity == 1 else { return nil }
            if day == date, case .loaded(let bundle) = model.bundles[date] { return bundle.day.strain.value }
            return byDate[day]?.strain
        }
        let start = request.start
        missingRows = days.contains { $0 >= start && byDate[$0] == nil }
    }

    var glass: Goop.CardGlass {
        values.contains { $0?.isFinite == true } ? .contour : .missing(veilOpacity: Goop.CardGlass.contour.veilOpacity)
    }

    /// The fetch to run, or nil when the snapshot already covers the week.
    @MainActor func fetchRequest(model: AppModel) -> HistoryRequest? {
        missingRows && model.valuesOpacity == 1 ? request : nil
    }

    @MainActor static func fetch(_ request: HistoryRequest, model: AppModel) async -> Fetched? {
        guard model.valuesOpacity == 1, !model.isFixture, let store = model.trendStore,
              let rows = try? await store.rows(from: request.start, to: request.end), !Task.isCancelled else { return nil }
        return (request, rows)
    }
}

struct GoopStrainArtwork: View {
    let recipe: GoopArtRecipe
    let scale: CGFloat
    let fade: Animation?
    var backdropState: GoopHomeBackdropState? = nil
    var echo: GoopEchoTarget.Builder? = nil

    @Environment(AppModel.self) private var model
    @State private var fetched: GoopStrainWeek.Fetched?

    var body: some View {
        let week = GoopStrainWeek(model: model, date: recipe.day.date, fetched: fetched)
        let request = recipe.request(.contour(week.values), scale: scale, glass: week.glass)
        GoopCachedArtwork(request: request, fade: fade, owner: .contour, backdropState: backdropState,
                          echo: echo?.target(artID: request.backdropID, glass: week.glass))
            .task(id: week.fetchRequest(model: model)) {
                guard let next = week.fetchRequest(model: model),
                      let rows = await GoopStrainWeek.fetch(next, model: model) else { return }
                fetched = rows
            }
            .onDisappear { fetched = nil }
    }
}
