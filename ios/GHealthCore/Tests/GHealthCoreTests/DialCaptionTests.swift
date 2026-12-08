import Testing
@testable import GHealthCore

@Test func recoveryCaptionNamesMissingOptionalInputs() throws {
    var day: Day = try fixture("day_full.json")
    let cases: [([String], String?)] = [
        ([], nil),
        (["skin_temperature"], "No skin temp"),
        (["respiratory_rate"], "No breathing rate"),
        (["respiratory_rate", "skin_temperature"], "No breathing or skin temp"),
        (["skin_temperature", "respiratory_rate"], "No breathing or skin temp"),
        (["new_optional_input"], "Partial data")
    ]
    day.recovery.confidence = .high
    for (missing, caption) in cases {
        day.recovery.components?.optionalMissing = missing
        #expect(DialCaption.recovery(day.recovery) == caption)
    }
    day.recovery.calibrating = true
    #expect(DialCaption.recovery(day.recovery) == "Calibrating")
    day.recovery.value = nil
    day.recovery.status = .pending
    day.recovery.reason = .noHrv
    #expect(DialCaption.recovery(day.recovery) == "Waiting for overnight HRV")
}

@Test func strainCaptionUsesHostConfidenceAndCoverage() throws {
    var day: Day = try fixture("day_full.json")
    day.strain.hrCoverage = 0.72
    day.strain.confidence = .high
    #expect(DialCaption.strain(day.strain) == nil)
    day.strain.confidence = .low
    #expect(DialCaption.strain(day.strain) == "Low data")
    day.strain.confidence = .medium
    #expect(DialCaption.strain(day.strain) == "Based on 72%")
    day.strain.hrCoverage = nil
    #expect(DialCaption.strain(day.strain) == nil)
    day.strain.value = nil
    day.strain.status = .pending
    day.strain.reason = .noHeartRate
    #expect(DialCaption.strain(day.strain) == "No heart rate yet today")
}
