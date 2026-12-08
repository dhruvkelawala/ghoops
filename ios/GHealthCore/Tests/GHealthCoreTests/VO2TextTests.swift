import Foundation
import Testing
@testable import GHealthCore

@Test(arguments: [
    ("low", "Low", "Build a base first: brisk walks or easy rides most days, adding time before speed.", true),
    ("below_average", "Below average", "Keep the easy days and add one harder session a week, where talking takes effort.", true),
    ("above_average", "Above average", "Add one interval session a week, such as 4 hard 4-minute efforts with 3 easy minutes between.", false),
    ("high", "High", "Keep mostly easy volume with one or two hard sessions, and change them every few weeks.", false)
])
func vo2SuggestionsFollowTheReportedLevel(_ key: String, _ name: String, _ advice: String, _ includesClinicianNote: Bool) throws {
    let day: Day = try fixture("day_vo2_male.json")
    var vo2 = day.vo2Max
    vo2.level = key
    let text = VO2Text(vo2, constants: day.scoreConstants?.vo2Max)
    #expect(text.level?.name == name)
    #expect(text.level?.label == name.uppercased())
    var expected = [advice, "Fitness changes over weeks, not days."]
    if includesClinicianNote { expected.append("If you have a heart condition, check with a clinician before hard exercise.") }
    #expect(text.suggestion == expected)
}

@Test func vo2SuggestionsAvoidHealthClaims() throws {
    let day: Day = try fixture("day_vo2_male.json")
    var vo2 = day.vo2Max
    for level in VO2Text.Level.allCases {
        vo2.level = level.rawValue
        for line in VO2Text(vo2, constants: day.scoreConstants?.vo2Max).suggestion {
            #expect(line.range(of: #"\b(risks?|diseases?|ages?|healthy|unhealthy)\b"#, options: [.regularExpression, .caseInsensitive]) == nil)
        }
    }
}

@Test func vo2TextLabelsThePublishedSource() throws {
    for (file, value, source): (String, String, String) in [
        ("day_vo2_male.json", "51.1", "ghoops estimate"),
        ("day_vo2_google.json", "44.5", "From Fitbit")
    ] {
        let day: Day = try fixture(file)
        #expect(day.vo2Max.estimated == true)
        let text = VO2Text(day.vo2Max, constants: day.scoreConstants?.vo2Max)
        #expect(text.value == value && text.sourceLabel == source)
        #expect(text.cardNote == nil && text.restingProgress == nil)
    }
}

@Test func vo2TextShowsBuildingAndMissingMaximumAsDifferentStates() throws {
    let day: Day = try fixture("day_new_user.json")
    let constants = day.scoreConstants?.vo2Max
    let building = VO2Text(day.vo2Max, constants: constants)
    #expect(building.value == "—" && building.sourceLabel == "No estimate yet")
    #expect(building.cardNote == "Needs resting heart rate on 7 of 14 days")
    #expect(building.restingProgress?.days == 4 && building.restingProgress?.needed == 7)
    #expect(building.missingDetail == "ghoops needs resting heart rate on 7 of the last 14 days. Wear your band overnight and it fills in by itself.")
    #expect(building.suggestion.isEmpty)

    var vo2 = day.vo2Max
    vo2.reason = .maxHrUnknown
    let missingMaximum = VO2Text(vo2, constants: constants)
    #expect(missingMaximum.restingProgress == nil)
    #expect(missingMaximum.missingDetail == "ghoops needs your age or a maximum heart rate. Add them in More, Profile.")
    #expect(missingMaximum.cardNote == missingMaximum.missingDetail)

    vo2.reason = .unknown("future_reason")
    let unknown = VO2Text(vo2, constants: constants)
    #expect(unknown.value == "—" && unknown.missingDetail == "No estimate yet")
    #expect(!unknown.opensProfile)
    #expect(unknown.cardNote == nil && unknown.restingProgress == nil)
}

@Test func vo2TextNudgesOnlyWhenBaselineSexIsUnset() throws {
    let day: Day = try fixture("day_full.json")
    let constants = day.scoreConstants?.vo2Max
    let unset = VO2Text(day.vo2Max, constants: constants)
    #expect(unset.value == "51.1" && unset.level == nil)
    #expect(unset.cardNote == "Levels need your sex for baselines. Set it in More, Profile.")
    #expect(unset.opensProfile)
    #expect(unset.levelsNote == "Levels need your sex for baselines.")
    #expect(unset.suggestion.first == "Keep the easy days and add one harder session a week, where talking takes effort.")

    var vo2 = day.vo2Max
    vo2.levelReason = "sex_not_stated"
    let withheld = VO2Text(vo2, constants: constants)
    #expect(withheld.value == "51.1" && withheld.level == nil && withheld.cardNote == nil)
    #expect(withheld.levelsNote == "You chose not to give your sex, so ghoops shows no levels.")

    vo2.levelReason = "age_out_of_range"
    let noAgeGroup = VO2Text(vo2, constants: constants)
    #expect(noAgeGroup.level == nil && noAgeGroup.cardNote == nil && noAgeGroup.levelsNote == nil)
}

@Test func vo2ScreenCopyComesFromTheHostsRowAndGap() throws {
    let google: Day = try fixture("day_vo2_google.json")
    let above = VO2Text(google.vo2Max, constants: google.scoreConstants?.vo2Max)
    #expect(above.summaryLabel == "ABOVE AVERAGE")
    #expect(above.group == "men 30–39")
    #expect(above.sentence == "Above average for men 30–39. 5.5 more reaches High.")
    #expect(above.reachTitle == "TO REACH HIGH" && above.gap == "5.5")
    #expect(above.estimateTitle == "ghoops's estimate")
    #expect(above.levelsSource == "Compared with lab tests of men 30–39 (FRIEND registry, 2022).")
    #expect(above.levelsSheetSource == "Men 30–39, from the FRIEND registry's treadmill tests (2022).")
    #expect(above.spoken == "Cardio fitness, 44.5 millilitres per kilogram per minute, above average, From Fitbit")
    let scale = try #require(above.scale)
    #expect(scale.bands.map(\.name) == ["LOW", "BELOW AVERAGE", "ABOVE AVERAGE", "HIGH"])
    #expect(scale.bands.map(\.range) == ["<29.8", "29.8–39.6", "39.7–49.9", "50.0+"])
    #expect(scale.bands.allSatisfy { $0.tone == .trend })
    #expect(above.levelIndex == 2)
    #expect(above.band?.low == 39.7 && above.band?.high == 50)

    let male: Day = try fixture("day_vo2_male.json")
    let high = VO2Text(male.vo2Max, constants: male.scoreConstants?.vo2Max)
    #expect(high.sentence == "High for men 30–39.")
    #expect(high.reachTitle == "STAY HIGH" && high.gap == nil && high.nextLevel == nil)
    #expect(high.band?.low == 50 && high.band?.high == nil)
    #expect(high.estimateTitle == "The estimate")
    #expect(high.restingNote == "Middle value of 14 of 14 days")

    var low = male.vo2Max
    low.level = "low"
    #expect(VO2Text(low, constants: male.scoreConstants?.vo2Max).band?.low == nil)
}

@Test func vo2ScreenWithoutLevelsKeepsOnlyTheNudgeAndTheTrend() throws {
    let day: Day = try fixture("day_full.json")
    let unset = VO2Text(day.vo2Max, constants: day.scoreConstants?.vo2Max)
    #expect(unset.summaryLabel == "LATEST")
    #expect(unset.sentence == "Levels need your sex for baselines. Set it in More, Profile.")
    #expect(unset.reachTitle == "TO IMPROVE" && unset.gap == nil)
    #expect(unset.scale == nil && unset.band == nil && unset.levelIndex == nil && unset.group == nil && unset.levelsSource == nil)
    #expect(unset.spoken == "Cardio fitness, 51.1 millilitres per kilogram per minute, ghoops estimate")

    var vo2 = day.vo2Max
    vo2.levelReason = "sex_not_stated"
    #expect(VO2Text(vo2, constants: day.scoreConstants?.vo2Max).sentence == nil)

    let building: Day = try fixture("day_new_user.json")
    let none = VO2Text(building.vo2Max, constants: building.scoreConstants?.vo2Max)
    #expect(none.sentence == nil && none.reachTitle == nil)
    #expect(none.summaryLabel == "LATEST")
    #expect(none.spoken == "Cardio fitness, no estimate yet, Needs resting heart rate on 7 of 14 days")
}

@Test func vo2SheetNamesEachMaximumSource() {
    #expect(VO2Text.maxSource("age_predicted_profile") == "Age formula")
    #expect(VO2Text.maxSource("age_predicted_birth_year") == "Age formula")
    #expect(VO2Text.maxSource("observed") == "Your workouts")
    #expect(VO2Text.maxSource("fitbit_zone_peak") == "Fitbit's zones")
    #expect(VO2Text.maxSource("override") == "Your setting")
    #expect(VO2Text.maxSource("future") == nil)
}
