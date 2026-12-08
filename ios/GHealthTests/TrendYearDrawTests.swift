import SwiftUI
import XCTest
@testable import GHealth
import GHealthCore

/// trends-year-spec.md §5 and the lead's 2026-12-03 answer: the app's time to draw a full year from fixture data.
/// Recorded, not gated; the median goes to acceptance.md beside the request timings.
@MainActor
final class TrendYearDrawTests: XCTestCase {
    func testDrawsAFullYearOfFixtureRows() throws {
        let snapshot = try XCTUnwrap(FixtureLoader.load(.fresh).cached?.snapshot)
        let window = TrendWindow(range: .year, end: snapshot.defaultDate)
        let template = snapshot.days.days
        let rows = GoopFormat.dates(from: window.start, to: window.end).enumerated().map { index, date in
            var row = template[index % template.count]
            row.date = date
            row.cycleStatus = date == snapshot.defaultDate ? "open" : "closed"
            return row
        }
        XCTAssertEqual(rows.count, 365)
        var timings: [[Double]] = []
        for metric in [TrendMetricKey.hrv, .strain] {
            var runs: [Double] = []
            for _ in 0..<5 {
                let start = CFAbsoluteTimeGetCurrent()
                let renderer = ImageRenderer(content: GoopTrendChart(rows: rows, metric: metric, window: window, typical: nil,
                                                                     comparison: snapshot.day.scoreConstants?.comparison, defaultDate: snapshot.defaultDate)
                    .frame(width: 382))
                renderer.scale = 3
                XCTAssertNotNil(renderer.uiImage)
                runs.append((CFAbsoluteTimeGetCurrent() - start) * 1000)
            }
            timings.append(runs)
            print("trend-year-draw \(metric.rawValue) ms runs=\(runs.map { String(format: "%.1f", $0) }) median=\(String(format: "%.1f", runs.sorted()[2]))")
        }
        XCTAssertEqual(timings.count, 2)
    }
}
