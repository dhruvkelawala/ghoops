import Foundation
import Testing
@testable import GHealthCore

@Test func vo2MaxIsAOneDecimalHealthLine() throws {
    let days: Days = try fixture("days_full.json")
    let latest = try #require(days.days.last)
    let metric = TrendMetricKey.vo2Max
    #expect(TrendMetricKey.allCases.filter { $0.group == .health }.contains(metric))
    #expect(metric.chart == .line && metric.color == .trendLine && metric.decimals == 1)
    #expect(metric.value(latest) == 51.1)
    #expect(metric.display(metric.value(latest), includeUnit: true) == "51.1 ml/kg/min")
    #expect(metric.display(50) == "50.0")
}

struct GoopTrendTests {
    @Test(arguments: [
        (TrendWindow.Range.week, "2026-03-04", "2026-02-25", "2026-03-03"),
        (.month, "2026-02-09", "2026-01-10", "2026-02-08"),
        (.sixMonths, "2025-09-12", "2025-03-16", "2025-09-11")
    ])
    func windowsAndNavigation(_ range: TrendWindow.Range, _ start: String, _ priorStart: String, _ priorEnd: String) {
        let window = TrendWindow(range: range, end: "2026-03-10")
        #expect(window.start == start)
        #expect(window.prior.start == priorStart)
        #expect(window.prior.end == priorEnd)
        #expect(!window.canNext(defaultDate: "2026-03-10"))
        #expect(window.canPrevious(oldestDate: priorEnd))
        #expect(!window.canPrevious(oldestDate: start))
        #expect(!window.canPrevious(oldestDate: nil))
        #expect(window.prior.next(defaultDate: "2026-03-10") == window)
        let near = TrendWindow(range: range, end: "2026-03-09")
        #expect(near.canNext(defaultDate: "2026-03-10"))
        #expect(near.next(defaultDate: "2026-03-10").end == "2026-03-10")
    }

    @Test func windowMeansIgnoreNullsAndRoundToMetricPrecision() throws {
        let snapshot: Snapshot = try fixture("preview/snapshot_fresh.json")
        var row = try #require(snapshot.days.days.last)
        row.date = "2026-03-10"; row.hrvRmssdMs = 56.4; row.strain = 12.34; row.asleepMinutes = 415
        var second = row; second.date = "2026-03-09"; second.hrvRmssdMs = 56.6; second.strain = 12.56; second.asleepMinutes = 416
        var missing = row; missing.date = "2026-03-08"; missing.hrvRmssdMs = nil
        var outside = row; outside.date = "2026-03-03"; outside.hrvRmssdMs = 100
        let window = TrendWindow(end: "2026-03-10")
        let summary = window.summary(rows: [row, second, missing, outside], metric: .hrv)
        #expect(summary.available == 2)
        #expect(summary.mean == 57)
        #expect(window.summary(rows: [row, second], metric: .strain).mean == 12.5)
        #expect(window.summary(rows: [row, second], metric: .hours).mean == 416)
        #expect(window.summary(rows: [missing], metric: .hrv).mean == nil)
    }

    @Test func sixMonthCurrentAndPriorUseFourBoundedRequestsAndCache() async throws {
        let body: Days = try fixture("days_full.json")
        let client = DaysStub(body: body)
        let store = TrendStore(defaultDate: "2026-03-10", seed: [], client: client)
        let window = TrendWindow(range: .sixMonths, end: "2026-03-10")
        let current = try await store.rows(from: window.start, to: window.end)
        let prior = try await store.rows(from: window.prior.start, to: window.prior.end)
        #expect(current.count == 180); #expect(prior.count == 180)
        let requests = await client.requests
        #expect(requests.count == 4)
        #expect(requests.allSatisfy { GoopFormat.dates(from: $0.0, to: $0.1).count <= 90 && $0.1 <= "2026-03-10" })
        #expect(requests.first?.1 == "2026-03-10")
        #expect(requests[1].1 == "2025-12-10")
        _ = try await store.rows(from: window.prior.start, to: window.end)
        #expect(await client.requests.count == 4)
    }

    @Test func snapshotRowsWinAndMissingRunsStaySeparate() async throws {
        let body: Days = try fixture("days_full.json")
        var seed = try #require(body.days.last)
        seed.date = "2026-03-08"; seed.hrvRmssdMs = 123
        let client = DaysStub(body: body)
        let store = TrendStore(defaultDate: "2026-03-10", seed: [seed], client: client)
        let rows = try await store.rows(from: "2026-03-06", to: "2026-03-12")
        #expect(rows.count == 5)
        #expect(rows.first { $0.date == "2026-03-08" }?.hrvRmssdMs == 123)
        let requests = await client.requests
        #expect(requests.count == 2)
        #expect(requests[0].0 == "2026-03-09" && requests[0].1 == "2026-03-10")
        #expect(requests[1].0 == "2026-03-06" && requests[1].1 == "2026-03-07")
    }

    @Test func failedChunkThrowsAndKeepsEarlierChunks() async throws {
        let body: Days = try fixture("days_full.json")
        let client = DaysStub(body: body, failure: 2)
        let store = TrendStore(defaultDate: "2026-03-10", seed: [], client: client)
        let window = TrendWindow(range: .sixMonths, end: "2026-03-10")
        await #expect(throws: ClientError.offline) { try await store.rows(from: window.start, to: window.end) }
        #expect(await client.requests.count == 2)
        let newest = try await store.rows(from: "2025-12-11", to: "2026-03-10")
        #expect(newest.count == 90)
        #expect(await client.requests.count == 2)
        let all = try await store.rows(from: window.start, to: window.end)
        #expect(all.count == 180)
        #expect(await client.requests.count == 3)
    }
}

extension GoopTrendTests {
    @Test(arguments: [
        ("2026-03-10", "2025-03-11", "2024-03-11", "2025-03-10"),
        ("2024-03-10", "2023-03-12", "2022-03-12", "2023-03-11")
    ])
    func yearWindowCoversThreeHundredSixtyFiveDays(_ end: String, _ start: String, _ priorStart: String, _ priorEnd: String) {
        let window = TrendWindow(range: .year, end: end)
        #expect(TrendWindow.Range.year.rawValue == "Y" && TrendWindow.Range.year.length == 365)
        #expect(window.start == start)
        #expect(window.prior.start == priorStart && window.prior.end == priorEnd)
        #expect(GoopFormat.dates(from: window.start, to: window.end).count == 365)
        #expect(TrendWindow.Range.selectable == [.week, .month, .sixMonths, .year])
    }

    @Test func yearLabelCarriesBothYears() {
        #expect(TrendWindow(range: .year, end: "2026-12-02").label == "DEC 3, 25 - DEC 2, 26")
        #expect(TrendWindow(range: .sixMonths, end: "2026-03-10").label == "SEP 12 - MAR 10, 26")
    }

    @Test func yearWeeksStartOnMondayAndLeaveEmptyWeeksAsGaps() throws {
        let body: Days = try fixture("days_full.json")
        func row(_ date: String, hrv: Double?, strain: Double? = nil, status: String = "closed") -> DayRow {
            var row = body.days[0]
            row.date = date; row.hrvRmssdMs = hrv; row.strain = strain; row.cycleStatus = status
            return row
        }
        let window = TrendWindow(range: .year, end: "2026-03-10")
        let rows = [row("2025-03-11", hrv: 40), row("2025-03-16", hrv: 60), row("2025-03-17", hrv: 90),
                    row("2026-03-09", hrv: 50, strain: 10), row("2026-03-10", hrv: 72, strain: 20, status: "open")]
        let weeks = window.weeks(rows: rows, metric: .hrv)
        #expect(weeks.count == 53)
        #expect(weeks.first == TrendWindow.Week(start: "2025-03-11", end: "2025-03-16", mean: 50))
        #expect(weeks[1].start == "2025-03-17" && weeks[1].end == "2025-03-23" && weeks[1].mean == 90)
        #expect(weeks[2].mean == nil)
        #expect(weeks.dropFirst().allSatisfy { TrendWindow.isMonday($0.start) })
        #expect(weeks.last?.start == "2026-03-09" && weeks.last?.end == "2026-03-10" && weeks.last?.mean == 61)
        #expect(weeks.filter { $0.mean != nil }.count == 3)

        let constants = ComparisonConstants(steadySd: 0.5)
        let geometric = try #require(window.weeks(rows: rows, metric: .hrv, comparison: constants).last?.mean)
        #expect(abs(geometric - (50.0 * 72.0).squareRoot()) < 0.5)
        #expect(window.weeks(rows: rows, metric: .strain, comparison: constants).last?.mean == 10)
    }

    @Test func storeRequestsOnlyDatesFromTheOldestStoredDay() async throws {
        let body: Days = try fixture("days_full.json")
        let client = DaysStub(body: body)
        let store = TrendStore(defaultDate: "2026-03-10", seed: [], client: client)
        let window = TrendWindow(range: .year, end: "2026-03-10")
        let oldest = GoopFormat.addingDays(-79, to: "2026-03-10")
        let rows = try await store.rows(from: window.start, to: window.end, oldest: oldest)
        #expect(rows.count == 80 && rows.first?.date == oldest)
        let requests = await client.requests
        #expect(requests.count == 1 && requests[0].0 == oldest && requests[0].1 == "2026-03-10")
        #expect(try await store.rows(from: window.prior.start, to: window.prior.end, oldest: oldest).isEmpty)
        #expect(await client.requests.count == 1)
    }

    @Test func fullYearWithoutAFloorPagesInNinetyDayRequests() async throws {
        let body: Days = try fixture("days_full.json")
        let client = DaysStub(body: body)
        let store = TrendStore(defaultDate: "2026-03-10", seed: [], client: client)
        let window = TrendWindow(range: .year, end: "2026-03-10")
        let rows = try await store.rows(from: window.start, to: window.end)
        #expect(rows.count == 365)
        let sizes = await client.requests.map { GoopFormat.dates(from: $0.0, to: $0.1).count }
        #expect(sizes == [90, 90, 90, 90, 5])
    }

    @Test func yearTrendSentenceCountsTheDaysWithData() {
        #expect(Insights.trend(metric: .hrv, length: 365, available: 80, average: 55)
            == "Your average HRV over these 365 days was 55 ms. 80 of 365 days have data.")
        #expect(Insights.trend(metric: .hrv, length: 365, available: 0, average: nil) == "No HRV data in these 365 days.")
        #expect(Insights.trend(metric: .hrv, length: 365, available: 30, average: 64, comparison: ComparisonConstants(steadySd: 0.5))
            == "Your average HRV over these 365 days was 64 ms. 30 of 365 days have data.")
        #expect(!Insights.trend(metric: .hrv, length: 180, available: 30, average: 64, comparison: ComparisonConstants(steadySd: 0.5)).contains("have data"))
    }
}

private actor DaysStub: DaysFetching {
    let body: Days
    let failure: Int?
    var requests: [(String, String)] = []
    init(body: Days, failure: Int? = nil) { self.body = body; self.failure = failure }
    func days(from: String, to: String) async throws -> Days {
        requests.append((from, to))
        if requests.count == failure { throw ClientError.offline }
        var response = body
        response.from = from; response.to = to
        response.days = GoopFormat.dates(from: from, to: to).map { date in
            var row = body.days[0]
            row.date = date
            return row
        }
        return response
    }
}

@Test func trendsShortFixtureStartsOnItsFirstBundledDaySoAYearNeedsNoFetch() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("trends-short-\(UUID())")
    defer { try? FileManager.default.removeItem(at: directory) }
    let resources = directory.appendingPathComponent("Fixtures")
    try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
    try FileManager.default.copyItem(at: fixtureRoot.appendingPathComponent("preview/snapshot_fresh.json"), to: resources.appendingPathComponent("snapshot_fresh.json"))
    let bundle = try #require(Bundle(url: directory))
    let snapshot = try #require(FixtureLoader.load(.trendsShort, bundle: bundle).cached?.snapshot)
    let first = try #require(snapshot.days.days.map(\.date).min())
    #expect(snapshot.status.store.oldestDate == first)
    let client = DaysStub(body: snapshot.days)
    let store = TrendStore(defaultDate: snapshot.defaultDate, seed: snapshot.days.days, client: client)
    let window = TrendWindow(range: .year, end: snapshot.defaultDate)
    let rows = try await store.rows(from: window.start, to: window.end, oldest: snapshot.status.store.oldestDate)
    #expect(rows.count == snapshot.days.days.count)
    #expect(await client.requests.isEmpty)
}
