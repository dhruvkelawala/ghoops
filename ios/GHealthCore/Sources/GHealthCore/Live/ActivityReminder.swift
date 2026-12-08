import Foundation

public struct ActivityReminder: Codable, Equatable, Sendable {
    public enum Cause: String, Codable, Sendable {
        case noHeartRate, paused
    }

    public let workoutID: String
    public let sport: String
    public let cause: Cause
    public let fireAt: Date
    private static let minutes = 30

    public var body: String {
        switch cause {
        case .noHeartRate:
            return "\(sport) has had no heart rate for \(Self.minutes) minutes. Open ghoops to end it or carry on."
        case .paused:
            return "\(sport) has been paused for \(Self.minutes) minutes. Open ghoops to end it or carry on."
        }
    }

    public struct Observation: Equatable, Sendable {
        let workoutID: String?
        let reminder: ActivityReminder?

        public init(session: ActivitySession?, at now: Date) {
            workoutID = session?.id
            reminder = session.flatMap { ActivityReminder.plan(for: $0, at: now) }
        }
    }

    public struct Schedule: Codable, Equatable, Sendable {
        private struct Registration: Codable, Equatable, Sendable {
            let reminder: ActivityReminder
            let fireAt: Date
        }

        private var workoutID: String?
        private var pending: Registration?
        private var used: Set<Cause> = []

        public init() {}

        public mutating func update(for observation: Observation, at now: Date) -> (cancel: ActivityReminder?, schedule: ActivityReminder?) {
            var cancel: ActivityReminder?
            if let pending, pending.reminder != observation.reminder {
                cancel = pending.reminder
                if now >= pending.fireAt { used.insert(pending.reminder.cause) }
                self.pending = nil
            }
            if workoutID != observation.workoutID {
                workoutID = observation.workoutID
                used.removeAll()
            }
            guard let reminder = observation.reminder, pending == nil, !used.contains(reminder.cause) else {
                return (cancel, nil)
            }
            return (cancel, reminder)
        }

        public mutating func didSchedule(_ reminder: ActivityReminder, fireAt: Date) {
            pending = Registration(reminder: reminder, fireAt: fireAt)
        }
    }

    static func plan(for session: ActivitySession, at now: Date) -> Self? {
        let cause: Cause
        let since: Date
        switch session.state {
        case .running:
            guard session.hrState(at: now) != .live else { return nil }
            cause = .noHeartRate
            let resumed = session.pauses.last?.end ?? session.start
            since = max(resumed, session.samples.last?.t ?? session.start)
        case .paused:
            guard let pause = session.pauses.last else { return nil }
            cause = .paused
            since = pause.start
        case .ended:
            return nil
        }
        return Self(workoutID: session.id, sport: session.displayName, cause: cause, fireAt: since.addingTimeInterval(TimeInterval(minutes * 60)))
    }
}
