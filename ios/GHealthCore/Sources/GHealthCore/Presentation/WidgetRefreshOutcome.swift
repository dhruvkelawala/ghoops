import Foundation

public enum WidgetRefreshOutcome: Equatable, Sendable {
    case keepCache, unpaired, revoke

    public init(error: any Error) {
        switch error as? ClientError {
        case .unauthorized: self = .revoke
        case .profileMismatch: self = .unpaired
        default: self = .keepCache
        }
    }
}

public struct WidgetSnapshotResult: Sendable {
    public let cached: CachedSnapshot?
    public let paired: Bool
    public let reloadAllTimelines: Bool

    public init(cached: CachedSnapshot?, paired: Bool, reloadAllTimelines: Bool = false) {
        self.cached = cached
        self.paired = paired
        self.reloadAllTimelines = reloadAllTimelines
    }
}

public enum WidgetSnapshotLoader {
    /// Refreshes a widget snapshot only when `allowRefresh` is true and the cache is older than the widget interval.
    /// Does not request `reloadAllTimelines` on routine refreshes, avoiding self-reload and multi-widget reload bursts.
    public static func load(
        cached: CachedSnapshot?,
        allowRefresh: Bool,
        now: Date,
        refresher: SnapshotRefresher = .shared,
        client: APIClient,
        store: SnapshotStore,
        onRevoke: () async -> Bool,
        isPaired: () -> Bool
    ) async -> WidgetSnapshotResult {
        var snapshot = cached
        if allowRefresh, RefreshPolicy(now: { now }).needsRefresh(fetchedAt: snapshot?.meta.fetchedAt, trigger: .widget) {
            do {
                snapshot = try await refresher.refresh(client: client, store: store, now: now)
            } catch {
                switch WidgetRefreshOutcome(error: error) {
                case .revoke:
                    let newlyRevoked = await onRevoke()
                    return WidgetSnapshotResult(cached: nil, paired: isPaired(), reloadAllTimelines: newlyRevoked)
                case .unpaired:
                    return WidgetSnapshotResult(cached: nil, paired: false)
                case .keepCache:
                    break
                }
            }
        }
        return WidgetSnapshotResult(cached: snapshot, paired: isPaired())
    }
}
