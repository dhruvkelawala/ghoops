import Foundation
import Synchronization

/// The reporting calendar named by a snapshot, with a device fallback for an unknown name.
public struct ReportingZone: Sendable {
    private static let appZone = Mutex(ReportingZone(nil))
    @TaskLocal private static var scopedZone: ReportingZone?

    public static var current: ReportingZone { scopedZone ?? appZone.withLock { $0 } }

    public static func setSnapshotZone(_ identifier: String?) {
        appZone.withLock { $0 = ReportingZone(identifier) }
    }

    public let identifier: String?
    private let knownZone: TimeZone?

    public init(_ identifier: String?) {
        self.identifier = identifier
        knownZone = identifier.flatMap(TimeZone.init(identifier:))
    }

    public var timeZone: TimeZone { knownZone ?? .autoupdatingCurrent }
    public var usesDeviceFallback: Bool { identifier != nil && knownZone == nil }

    public var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    public func withValue<T>(_ format: () throws -> T) rethrows -> T {
        try Self.$scopedZone.withValue(self, operation: format)
    }

    public func caution(providerZone: String?, host: HostName) -> String? {
        guard let identifier else { return nil }
        if usesDeviceFallback {
            return "This iPhone doesn't know the time zone \(identifier). Times show in the iPhone's zone."
        }
        guard let providerZone, providerZone != identifier else { return nil }
        return "Google Health uses \(providerZone). Run ghoops timezone set on \(host.phrase) if you've moved."
    }

    func day(_ date: String) -> DateInterval? {
        noon(date).flatMap { calendar.dateInterval(of: .day, for: $0) }
    }

    func noon(_ date: String) -> Date? {
        let formatter = formatter("yyyy-MM-dd HH")
        let text = date + " 12" // goop-lint: allow enginenumber: noon for civil date parsing
        guard let value = formatter.date(from: text), formatter.string(from: value) == text else { return nil }
        return value
    }

    func wall(on day: DateInterval, hour: Int, minute: Int) -> Date? {
        let calendar = calendar
        let start = calendar.dateComponents([.hour, .minute], from: day.start)
        if hour * 60 + minute < (start.hour ?? 0) * 60 + (start.minute ?? 0) { return day.start }
        guard let value = calendar.nextDate(after: day.start.addingTimeInterval(-1), matching: DateComponents(hour: hour, minute: minute, second: 0),
                                            matchingPolicy: .nextTime, repeatedTimePolicy: .last),
              value < day.end else { return nil }
        return value
    }

    func formatter(_ pattern: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern
        return formatter
    }
}
