import Testing
@testable import GHealthCore

@Test func recoveryCaptionShowsOnlyCalibratingWhileVoiceOverNamesMissingInputs() throws {
    var day: Day = try fixture("day_full.json")
    let cases: [([String], String?)] = [
        ([], nil),
        (["skin_temperature"], "no skin temp"),
        (["respiratory_rate"], "no breathing rate"),
        (["respiratory_rate", "skin_temperature"], "no breathing or skin temp"),
        (["skin_temperature", "respiratory_rate"], "no breathing or skin temp"),
        (["new_optional_input"], "partial data")
    ]
    day.recovery.confidence = .high
    for (missing, spoken) in cases {
        day.recovery.components?.optionalMissing = missing
        #expect(DialCaption.recovery(day.recovery) == nil)
        #expect(DialCaption.recoverySpoken(day.recovery) == spoken)
    }
    day.recovery.calibrating = true
    day.recovery.components?.optionalMissing = []
    #expect(DialCaption.recovery(day.recovery) == "Calibrating")
    #expect(DialCaption.recoverySpoken(day.recovery) == "calibrating")
    day.recovery.components?.optionalMissing = ["skin_temperature"]
    #expect(DialCaption.recovery(day.recovery) == "Calibrating")
    #expect(DialCaption.recoverySpoken(day.recovery) == "calibrating, no skin temp")
    day.recovery.value = nil
    day.recovery.status = .pending
    day.recovery.reason = .noHrv
    #expect(DialCaption.recovery(day.recovery) == "Waiting for overnight HRV")
    #expect(DialCaption.recoverySpoken(day.recovery) == nil)
}

@Test func strainCaptionStaysCleanWhileVoiceOverSpeaksConfidenceAndCoverage() throws {
    var day: Day = try fixture("day_full.json")
    day.strain.hrCoverage = 0.72
    day.strain.confidence = .high
    #expect(DialCaption.strain(day.strain) == nil)
    #expect(DialCaption.strainSpoken(day.strain) == nil)
    day.strain.confidence = .low
    #expect(DialCaption.strain(day.strain) == nil)
    #expect(DialCaption.strainSpoken(day.strain) == "low data")
    day.strain.confidence = .medium
    #expect(DialCaption.strain(day.strain) == nil)
    #expect(DialCaption.strainSpoken(day.strain) == "based on 72%")
    day.strain.hrCoverage = nil
    #expect(DialCaption.strain(day.strain) == nil)
    #expect(DialCaption.strainSpoken(day.strain) == nil)
    day.strain.value = nil
    day.strain.status = .pending
    day.strain.reason = .noHeartRate
    #expect(DialCaption.strain(day.strain) == "No heart rate yet today")
    #expect(DialCaption.strainSpoken(day.strain) == nil)
}
