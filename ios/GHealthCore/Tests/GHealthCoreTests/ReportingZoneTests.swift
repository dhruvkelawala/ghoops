import Foundation
import Testing
@testable import GHealthCore

struct ReportingZoneTests {
    @Test func sharedCalendarCases() throws {
        struct Cases: Decodable { let cases: [Vector] }
        struct Vector: Decodable {
            let name: String
            let zone: String
            let date: String
            let start: Date
            let end: Date
            let minutes: Int
            let dates: [String: String]
            let wall: [String: Date]
        }

        let vectors = try fixture("timezone/cases.json", as: Cases.self).cases
        for vector in vectors {
            let zone = ReportingZone(vector.zone)
            try zone.withValue {
                let day = try #require(zone.day(vector.date), Comment(rawValue: vector.name))
                #expect(day.start == vector.start, Comment(rawValue: vector.name))
                #expect(day.end == vector.end, Comment(rawValue: vector.name))
                #expect(day.duration / 60 == Double(vector.minutes), Comment(rawValue: vector.name))
                for (instant, date) in vector.dates {
                    let time = try #require(ISO8601DateFormatter().date(from: instant))
                    #expect(GoopFormat.dateKey(time) == date, Comment(rawValue: vector.name))
                }
                for (key, instant) in vector.wall {
                    let minutes = try #require(Int(key))
                    #expect(zone.wall(on: day, hour: minutes / 60, minute: minutes % 60) == instant, Comment(rawValue: vector.name))
                }
            }
        }
    }

    @Test(arguments: [("Asia/Singapore", "00:30"), ("Europe/London", "16:30")])
    func formatsInstantsInTheReportingZoneAndKeepsCivilDates(identifier: String, time: String) throws {
        let instant = try #require(ISO8601DateFormatter().date(from: "2026-03-10T16:30:00Z"))
        ReportingZone(identifier).withValue {
            #expect(Format.time(instant) == time)
            #expect(Format.date("2026-03-11") == "Wed 11 Mar")
        }
    }

    @Test func unknownZoneWarnsAndUsesTheDeviceZone() {
        let zone = ReportingZone("Test/Unknown")
        #expect(zone.timeZone.identifier == TimeZone.autoupdatingCurrent.identifier)
        #expect(zone.usesDeviceFallback)
        #expect(zone.caution(providerZone: "Asia/Singapore", host: HostName("Studio")) ==
                "This iPhone doesn't know the time zone Test/Unknown. Times show in the iPhone's zone.")
        #expect(ReportingZone(nil).caution(providerZone: nil, host: .unknown) == nil)
    }

    @Test func timezoneMismatchHasItsOwnRecoveryReason() throws {
        let reason = try JSONCoding.decoder().decode(Reason.self, from: Data("\"timezone_mismatch\"".utf8))
        #expect(reason == .timezoneMismatch)
        #expect(ReasonText.score(reason, status: .unavailable) == "Google dated this night's readings in another time zone.")
    }
}
