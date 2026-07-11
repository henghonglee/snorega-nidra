import Foundation
import Testing
@testable import SnoregaNidraKit

private let start = Date(timeIntervalSinceReferenceDate: 0)

private func epoch(battery: Double, charging: Bool) -> SensorEpoch {
    SensorEpoch(
        timestamp: start,
        motionActivity: 0.02,
        audioLevel: 0.1,
        breathingRegularity: 0.8,
        batteryLevel: battery,
        isCharging: charging
    )
}

@Suite struct BatteryGuardTests {
    let config = SleepSessionConfig(targetWakeTime: start.addingTimeInterval(8 * 3600))

    @Test func lowBatteryUnpluggedFiresOnce() {
        var guardian = BatteryGuard()
        let first = guardian.check(epoch(battery: 0.06, charging: false), config: config)
        // Latched: never fires a second time even if still low.
        let second = guardian.check(epoch(battery: 0.05, charging: false), config: config)
        #expect(first)
        #expect(!second)
    }

    @Test func lowBatteryWhileChargingIsFine() {
        var guardian = BatteryGuard()
        let fired = guardian.check(epoch(battery: 0.06, charging: true), config: config)
        #expect(!fired)
    }

    @Test func healthyBatteryIsFine() {
        var guardian = BatteryGuard()
        let fired = guardian.check(epoch(battery: 0.08, charging: false), config: config)
        #expect(!fired)
    }
}
