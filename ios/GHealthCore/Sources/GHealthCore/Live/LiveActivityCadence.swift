import Foundation

public enum LiveActivityCadence {
    public static func shouldUpdate(after elapsed: TimeInterval, paused: Bool, appActive: Bool, changed: Bool, targetReached: Bool) -> Bool {
        let interval: TimeInterval = paused && !appActive ? 15 : 2
        return targetReached || (changed && elapsed >= interval)
    }
}
