import Foundation
import Testing
@testable import SnoregaNidraKit

@Suite struct NightScenarioTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)
    var config: SleepSessionConfig {
        SleepSessionConfig(targetWakeTime: start.addingTimeInterval(8 * 3600))
    }

    @Test func sameSeedProducesIdenticalEpochs() {
        let scenario = NightScenario(
            start: start,
            segments: [.restless(minutes: 10), .sleep(.deep, minutes: 30)],
            seed: 7)
        #expect(scenario.epochs(config: config) == scenario.epochs(config: config))
    }

    @Test func differentSeedsDiffer() {
        let segments: [ScenarioSegment] = [.restless(minutes: 10)]
        let a = NightScenario(start: start, segments: segments, seed: 1).epochs(config: config)
        let b = NightScenario(start: start, segments: segments, seed: 2).epochs(config: config)
        #expect(a != b)
    }

    @Test func segmentDurationsProduceCorrectEpochCounts() {
        let scenario = NightScenario(
            start: start,
            segments: [.restless(minutes: 10), .still(minutes: 5), .sleep(.light, minutes: 15)])
        let epochs = scenario.epochs(config: config)
        #expect(epochs.count == (10 + 5 + 15) * 2)  // 30 s epochs
        #expect(epochs.first?.timestamp == start)
        #expect(epochs.last?.endTimestamp == start.addingTimeInterval(30 * 60))
    }

    @Test func deepSleepEpochsAreBelowQuietThresholds() {
        let scenario = NightScenario(start: start, segments: [.sleep(.deep, minutes: 30)])
        for epoch in scenario.epochs(config: config) {
            #expect(epoch.motionActivity < config.motionQuietThreshold)
            #expect(epoch.audioLevel < config.audioQuietThreshold)
        }
    }

    @Test func snoringEpochsCarryTheIntensity() {
        let scenario = NightScenario(start: start, segments: [.snoring(minutes: 10, intensity: 0.8)])
        for epoch in scenario.epochs(config: config) {
            #expect(abs(epoch.snoreScore - 0.8) < 0.1)
        }
    }

    @Test func batteryDrainRampsDownToTarget() {
        let scenario = NightScenario(
            start: start,
            segments: [
                .sleep(.deep, minutes: 30),
                .batteryDrain(to: 0.05, charging: false),
                .sleep(.deep, minutes: 60),
            ])
        let epochs = scenario.epochs(config: config)
        #expect(epochs.first?.batteryLevel == 1.0)
        #expect(epochs.first?.isCharging == true)
        let last = epochs.last!
        #expect(last.batteryLevel <= 0.06)
        #expect(!last.isCharging)
        // Monotonically non-increasing after the drain marker.
        let tail = epochs.suffix(120).map(\.batteryLevel)
        #expect(tail == tail.sorted(by: >))
    }
}
