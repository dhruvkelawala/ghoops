import Foundation
import Testing
@testable import GHealthCore

struct TimeZoneFixture: Decodable {
    let cases: [DayCase]

    struct DayCase: Decodable {
        let name: String
        let zone: String
        let date: String
        let start: Date
        let end: Date
        let minutes: Int
        let dates: [String: String]
        let wall: [Int: Date]
    }
}

@Test func sharedCalendarCasesDecode() throws {
    let vectors: TimeZoneFixture = try fixture("timezone/cases.json")
    #expect(vectors.cases.count == 5)
    for day in vectors.cases {
        #expect(day.end.timeIntervalSince(day.start) == Double(day.minutes) * 60, "\(day.name)")
    }
}
