#if DEBUG
import Foundation
import GHealthCore

/// Serves `week` from the bundled previews: `week_last` for a date before this week, `week_this` otherwise.
/// `-GHealthWeekFixture empty` blanks both weeks, `offline` fails like a missing connection, `missing` answers like a Mac without the route.
struct FixtureWeekClient: WeekFetching {
    var mode: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-GHealthWeekFixture"), args.indices.contains(index + 1) else { return nil }
        return args[index + 1]
    }()
    func week(date: String?) async throws -> Week {
        switch mode {
        case "offline": throw ClientError.offline
        case "missing": throw ClientError.notFound
        default: break
        }
        let this = try load("week_this")
        let week = if let date, date < this.from { try load("week_last") } else { this }
        return mode == "empty" ? WeekPreview.empty(week) : week
    }
    private func load(_ name: String) throws -> Week {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Fixtures") else { throw ClientError.incompatibleVersion }
        return try JSONCoding.decoder().decode(Week.self, from: Data(contentsOf: url))
    }
}
#endif
