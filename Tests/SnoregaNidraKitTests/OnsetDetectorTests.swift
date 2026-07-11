import Foundation
import Testing
@testable import SnoregaNidraKit

private let start = Date(timeIntervalSinceReferenceDate: 0)

private func epoch(_ index: Int, motion: Double, audio: Double) -> SensorEpoch {
    SensorEpoch(
        timestamp: start.addingTimeInterval(Double(index) * 30),
        motionActivity: motion,
        audioLevel: audio,
        breathingRegularity: 0.7
    )
}

@Suite struct OnsetDetectorTests {
    let config = SleepSessionConfig(targetWakeTime: start.addingTimeInterval(8 * 3600))

    @Test func firesOnTwentiethConsecutiveQuietEpoch() {
        var detector = OnsetDetector()
        var fired: [Int] = []
        for i in 0..<25 {
            if detector.observe(epoch(i, motion: 0.05, audio: 0.1), config: config) {
                fired.append(i)
            }
        }
        #expect(fired == [19])
    }

    @Test func restlessEpochResetsCounter() {
        var detector = OnsetDetector()
        var firedAt: Int?
        for i in 0..<45 {
            // Epoch 19 is restless: high motion breaks the quiet run.
            let restless = i == 19
            let e = epoch(i, motion: restless ? 0.8 : 0.05, audio: restless ? 0.5 : 0.1)
            if detector.observe(e, config: config), firedAt == nil {
                firedAt = i
            }
        }
        // Quiet run restarts at epoch 20, completes 20 epochs later at epoch 39.
        #expect(firedAt == 39)
    }

    @Test func loudButStillEpochAlsoResets() {
        var detector = OnsetDetector()
        var fired = false
        for i in 0..<20 {
            let e = epoch(i, motion: 0.05, audio: i == 10 ? 0.9 : 0.1)
            if detector.observe(e, config: config) { fired = true }
        }
        #expect(!fired)
    }

    @Test func firesOnlyOnce() {
        var detector = OnsetDetector()
        var count = 0
        for i in 0..<60 {
            if detector.observe(epoch(i, motion: 0.02, audio: 0.05), config: config) {
                count += 1
            }
        }
        #expect(count == 1)
    }
}
