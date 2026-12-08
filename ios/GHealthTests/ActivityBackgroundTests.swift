import Foundation
import XCTest
@testable import GHealth
import GHealthCore

@MainActor
final class ActivityBackgroundTests: XCTestCase {
    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("activity-bg-tests-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testBackgroundingWithOnlyPickerOpenStopsBluetoothAndForegroundRestartsIt() {
        let spy = SpyHeartRateSource()
        let controller = ActivityController(directory: directory, source: spy)

        controller.openPicker(workouts: [])
        XCTAssertEqual(spy.starts, 1)
        XCTAssertEqual(spy.stops, 0)

        controller.didEnterBackground()
        XCTAssertFalse(controller.appActive)
        XCTAssertEqual(spy.stops, 1)

        controller.didBecomeActive()
        XCTAssertTrue(controller.appActive)
        XCTAssertEqual(spy.starts, 2)
    }

    func testBackgroundingWithPickerClosedNeverStartsBluetoothOnForeground() {
        let spy = SpyHeartRateSource()
        let controller = ActivityController(directory: directory, source: spy)

        controller.didEnterBackground()
        XCTAssertEqual(spy.stops, 1)

        controller.didBecomeActive()
        XCTAssertEqual(spy.starts, 0)
    }

    func testBackgroundingDuringActiveWorkoutKeepsBluetoothRunning() async {
        let spy = SpyHeartRateSource()
        let controller = ActivityController(directory: directory, source: spy)
        controller.session = ActivitySession(sport: .sport("BOXING"), now: .now)
        spy.start()

        controller.didEnterBackground()
        XCTAssertFalse(controller.appActive)
        XCTAssertEqual(spy.stops, 0)

        controller.didBecomeActive()
        XCTAssertTrue(controller.appActive)
        XCTAssertEqual(spy.starts, 1)
    }

    func testReminderTapOpensMatchingWorkoutAfterRestore() async throws {
        let now = Date.now
        var session = ActivitySession(sport: .sport("BOXING"), now: now.addingTimeInterval(-600))
        session.pause(at: now)
        let store = ActivityStore(directory: directory)
        try await store.saveSession(session, now: now)
        let controller = ActivityController(directory: directory, source: SpyHeartRateSource())

        controller.openFromReminder(workoutID: session.id)
        XCTAssertFalse(controller.livePresented)
        await controller.retrySavedData()
        XCTAssertTrue(controller.livePresented)
        XCTAssertEqual(controller.session?.state, .paused)

        controller.livePresented = false
        controller.openFromReminder(workoutID: UUID().uuidString)
        XCTAssertFalse(controller.livePresented)
    }
}

@MainActor
private final class SpyHeartRateSource: HeartRateSource {
    private(set) var state: HeartRateConnection = .searching
    var onSample: ((HeartRateSample) -> Void)?
    var onState: ((HeartRateConnection) -> Void)?
    private(set) var starts = 0
    private(set) var stops = 0

    func start() { starts += 1 }
    func stop() { stops += 1 }
    func connect(id: UUID) {}
}
