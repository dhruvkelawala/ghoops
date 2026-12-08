import CoreBluetooth
import Foundation
import XCTest
@testable import GHealth
import GHealthCore

@MainActor
final class BluetoothHeartRateSourceTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "bluetooth-hr-source-tests"
    private let rememberedKey = "goop.hr.peripheral"

    override func setUp() async throws {
        UserDefaults().removePersistentDomain(forName: suite)
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() async throws {
        UserDefaults().removePersistentDomain(forName: suite)
    }

    func testWillRestoreStateWhenInactiveDisconnectsRememberedAndOtherPeripheralsOncePoweredOn() {
        let rememberedID = UUID()
        let otherID = UUID()
        defaults.set(rememberedID.uuidString, forKey: rememberedKey)

        let central = FakeCentral(state: .unknown)
        let remembered = FakePeripheral(identifier: rememberedID, displayName: "Fitbit Air", connectionState: .connected)
        let other = FakePeripheral(identifier: otherID, displayName: "Other Sensor", connectionState: .connected)
        let source = BluetoothHeartRateSource(defaults: defaults, makeCentral: { _ in central })

        // CoreBluetooth calls willRestoreState before centralManagerDidUpdateState(.poweredOn).
        source.handleRestore(peripherals: [remembered, other], on: central)
        XCTAssertTrue(central.cancelled.isEmpty, "CoreBluetooth ignores cancel before .poweredOn")
        XCTAssertEqual(remembered.discoveredServicesCount, 0)
        XCTAssertFalse(remembered.delegateAttached)

        central.state = .poweredOn
        source.handleStateUpdate(central)

        XCTAssertEqual(Set(central.cancelled), [rememberedID, otherID])
        XCTAssertEqual(central.stopScanCount, 1)
        XCTAssertEqual(central.scanCount, 0)
        XCTAssertEqual(remembered.discoveredServicesCount, 0)
    }

    func testWillRestoreStateWhenActiveKeepsRememberedAndCancelsOthersOncePoweredOn() {
        let rememberedID = UUID()
        let otherID = UUID()
        defaults.set(rememberedID.uuidString, forKey: rememberedKey)

        let central = FakeCentral(state: .unknown)
        let remembered = FakePeripheral(identifier: rememberedID, displayName: "Fitbit Air", connectionState: .connected)
        let other = FakePeripheral(identifier: otherID, displayName: "Other Sensor", connectionState: .connected)
        let source = BluetoothHeartRateSource(defaults: defaults, makeCentral: { _ in central })

        source.start()
        source.handleRestore(peripherals: [remembered, other], on: central)
        XCTAssertTrue(central.cancelled.isEmpty)
        XCTAssertTrue(remembered.delegateAttached)
        XCTAssertEqual(remembered.discoveredServicesCount, 0)

        central.state = .poweredOn
        source.handleStateUpdate(central)

        XCTAssertEqual(central.cancelled, [otherID])
        XCTAssertEqual(remembered.discoveredServicesCount, 1)
        XCTAssertEqual(central.scanCount, 0)
    }

    func testStopWhileNotPoweredOnStillCancelsConnectionAndStopsScanOnPowerOn() {
        let bandID = UUID()
        defaults.set(bandID.uuidString, forKey: rememberedKey)

        let central = FakeCentral(state: .unknown)
        let band = FakePeripheral(identifier: bandID, displayName: "Fitbit Air", connectionState: .connected)
        let source = BluetoothHeartRateSource(defaults: defaults, makeCentral: { _ in central })

        source.start()
        source.handleRestore(peripherals: [band], on: central)
        source.stop()
        XCTAssertTrue(central.cancelled.isEmpty)

        central.state = .poweredOn
        source.handleStateUpdate(central)

        XCTAssertEqual(central.cancelled, [bandID])
        XCTAssertEqual(central.stopScanCount, 1)
        XCTAssertEqual(central.scanCount, 0)
    }

    func testUnexpectedMeasurementWhenInactiveDisconnectsPeripheral() {
        let bandID = UUID()
        let central = FakeCentral(state: .poweredOn)
        let band = FakePeripheral(identifier: bandID, displayName: "Fitbit Air", connectionState: .connected)
        let source = BluetoothHeartRateSource(defaults: defaults, makeCentral: { _ in central })

        source.start()
        source.stop()
        var samples: [HeartRateSample] = []
        source.onSample = { samples.append($0) }

        source.handleMeasurement(from: band, characteristic: nil, data: Data([0x00, 128]), error: nil)

        XCTAssertTrue(samples.isEmpty)
        XCTAssertEqual(central.cancelled, [bandID])
    }
}

private final class FakePeripheral: HeartRatePeripheral {
    let identifier: UUID
    let displayName: String?
    var connectionState: CBPeripheralState
    private(set) var delegateAttached = false
    private(set) var discoveredServicesCount = 0

    init(identifier: UUID, displayName: String?, connectionState: CBPeripheralState) {
        self.identifier = identifier
        self.displayName = displayName
        self.connectionState = connectionState
    }

    func attachDelegate(_ delegate: any CBPeripheralDelegate) { delegateAttached = true }
    func discoverHeartRateService(_ service: CBUUID) { discoveredServicesCount += 1 }
}

private final class FakeCentral: HeartRateCentral {
    var state: CBManagerState
    private(set) var scanCount = 0
    private(set) var stopScanCount = 0
    private(set) var connected: [UUID] = []
    private(set) var cancelled: [UUID] = []

    init(state: CBManagerState) { self.state = state }

    func scan(service: CBUUID) { scanCount += 1 }
    func stopScan() { stopScanCount += 1 }
    func connect(_ peripheral: any HeartRatePeripheral) { connected.append(peripheral.identifier) }
    func cancel(_ peripheral: any HeartRatePeripheral) { cancelled.append(peripheral.identifier) }
}
