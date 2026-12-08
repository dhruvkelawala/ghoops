import Foundation
import WidgetKit
import GHealthCore

struct ScoresEntry: TimelineEntry {
    let date: Date
    let data: WidgetData
    let metric: ScoreMetric
    let line: LockExtraLine
    /// The Ridge slice for this entry's family and state; nil on the Lock Screen and while the Ridge flag is off.
    var art: RidgeArt? = nil
    /// The widget gallery's placeholder, drawn redacted over the grey ridge.
    var placeholder = false
}

struct ScoresProvider<Configuration: ScoresConfiguration>: AppIntentTimelineProvider {
    typealias Intent = Configuration
    typealias Entry = ScoresEntry

    func placeholder(in context: Context) -> ScoresEntry {
        var painter = RidgePainter(context: context)
        let data = WidgetData(cached: nil, paired: true, date: .now)
        return ScoresEntry(date: .now, data: data, metric: .recovery, line: .none, art: painter.art(for: data), placeholder: true)
    }
    func snapshot(for configuration: Configuration, in context: Context) async -> ScoresEntry {
        let data = await load(allowRefresh: !context.isPreview)
        var painter = RidgePainter(context: context)
        return ScoresEntry(date: data.date, data: data, metric: configuration.selectedMetric, line: configuration.extraLine, art: painter.art(for: data))
    }
    func timeline(for configuration: Configuration, in context: Context) async -> Timeline<ScoresEntry> {
        let data = await load(allowRefresh: true)
        var painter = RidgePainter(context: context)
        let entries = (0..<5).map { index in
            let date = data.date.addingTimeInterval(Double(index) * 15 * 60)
            let entry = WidgetData(cached: data.cached, paired: data.paired, date: date)
            return ScoresEntry(date: date, data: entry, metric: configuration.selectedMetric, line: configuration.extraLine, art: painter.art(for: entry))
        }
        return Timeline(entries: entries, policy: .after(data.date.addingTimeInterval(30 * 60)))
    }
    private func load(allowRefresh: Bool) async -> WidgetData {
        let now = Date.now
        guard let directory = SharedAppGroup.directory,
              let keychainGroup = Bundle.main.object(forInfoDictionaryKey: "SharedKeychainGroup") as? String else { return WidgetData(cached: nil, paired: false, date: now) }
        let pairing = PairingRepository(suiteName: SharedAppGroup.id, accessGroup: keychainGroup)
        try? await pairing.migrateLegacy()
        let pairedMac: @Sendable () -> PairedMac? = {
            PairingRepository.current(accessGroup: keychainGroup, suiteName: SharedAppGroup.id)?.mac
        }
        let store = SnapshotStore(directory: directory, pairedMac: pairedMac)
        guard let credentials = try? await pairing.credentials() else {
            await pairing.deleteRevokedCache(from: store)
            return WidgetData(cached: nil, paired: false, date: now)
        }
        var cached = try? await store.load()
        if cached?.meta.mac.matches(credentials.mac) != true { cached = nil }
        let loaded = await WidgetSnapshotLoader.load(
            cached: cached,
            allowRefresh: allowRefresh,
            now: now,
            client: credentials.client(widget: true),
            store: store,
            onRevoke: { await pairing.recordRevocation(of: credentials, cache: store) },
            isPaired: { pairedMac() != nil }
        )
        if loaded.reloadAllTimelines { WidgetCenter.shared.reloadAllTimelines() }
        guard loaded.paired else { return WidgetData(cached: nil, paired: false, date: now) }
        let current = pairedMac()
        cached = loaded.cached
        if cached?.meta.mac.matches(current) != true { cached = nil }
        return WidgetData(cached: cached, paired: current != nil, date: now)
    }
}

/// Renders each distinct Ridge slice a timeline needs once, at the widget's pixel size (widgets-redesign-spec §3.2).
private struct RidgePainter {
    let window: RidgeSlice.Window?
    let size: CGSize
    let scale: CGFloat
    private var rendered: [NightRidgeNight?: RidgeArt?] = [:]

    init(context: TimelineProviderContext) {
        window = RidgeSlice.window(for: context.family)
        size = context.displaySize
        scale = RidgeSlice.scale
    }

    mutating func art(for data: WidgetData) -> RidgeArt? {
        guard let window else { return nil }
        let model = data.ridge
        if let art = rendered[model.night] { return art }
        let base = GoopBackgroundSeed.stored(in: UserDefaults(suiteName: SharedAppGroup.id)) ?? 0
        let image = data.zone.withValue {
            RidgeSlice.render(night: model.night, date: model.artDate, seed: GoopBackgroundSeed.day(model.artDate, base: base),
                              slice: window, size: size, scale: scale)
        }
        let art = image.map(RidgeArt.init)
        rendered[model.night] = art
        return art
    }
}
