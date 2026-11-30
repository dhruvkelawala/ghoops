public struct SleepingHRText: Sendable {
    public let average: String
    public let lowest: String
    public let belowResting: String
    public let lowestTime: String
    public let timeAsleepAfterLowest: String?
    public let dropFromDaytime: String
    public let daytimeAverage: String?
    public let footnote: String?

    public init?(_ sleepingHR: SleepingHR?) {
        guard let sleepingHR else { return nil }
        average = sleepingHR.meanBpm.map(String.init) ?? "—"
        lowest = sleepingHR.lowestBpm.map(String.init) ?? "—"
        belowResting = sleepingHR.belowRestingPct.map(String.init) ?? "—"
        lowestTime = GoopFormat.time(sleepingHR.lowestAt)
        timeAsleepAfterLowest = sleepingHR.asleepAfterLowestMinutes.map { "\(GoopFormat.duration($0)) asleep after it" }
        dropFromDaytime = sleepingHR.dropFromDaytimePct.map(String.init) ?? "—"
        daytimeAverage = sleepingHR.daytimeMeanBpm.map { "Daytime average \($0) bpm" }
        footnote = sleepingHR.restingHrBpm.map {
            "Resting heart rate is Fitbit's, \($0) bpm for this day. Below resting is the share of time asleep under it."
        }
    }
}
