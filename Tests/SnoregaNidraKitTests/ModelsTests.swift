import Foundation
import Testing
@testable import SnoregaNidraKit

@Suite struct ModelsTests {
    @Test func configDefaults() {
        let config = SleepSessionConfig(targetWakeTime: Date(timeIntervalSinceReferenceDate: 100_000))
        #expect(config.wakeWindowRadius == 15 * 60)
        #expect(config.onsetStillnessDuration == 10 * 60)
        #expect(config.epochDuration == 30)
        #expect(config.nidraFadeDuration == 60)
        #expect(config.batteryAlarmThreshold == 0.07)
    }

    @Test func sensorEpochCodableRoundTrip() throws {
        let epoch = SensorEpoch(
            timestamp: Date(timeIntervalSinceReferenceDate: 42),
            duration: 30,
            motionActivity: 0.12,
            audioLevel: 0.3,
            breathingRegularity: 0.8,
            snoreScore: 0.1,
            batteryLevel: 0.95,
            isCharging: true
        )
        let data = try JSONEncoder().encode(epoch)
        let decoded = try JSONDecoder().decode(SensorEpoch.self, from: data)
        #expect(decoded.timestamp == epoch.timestamp)
        #expect(decoded.motionActivity == 0.12)
        #expect(decoded.isCharging)
    }

    @Test func wakeWindowBounds() {
        let target = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let config = SleepSessionConfig(targetWakeTime: target)
        #expect(config.wakeWindowStart == target.addingTimeInterval(-900))
        #expect(config.wakeDeadline == target.addingTimeInterval(900))
    }
}
