import Foundation
import Testing
@testable import SnoregaNidraKit

private let start = Date(timeIntervalSinceReferenceDate: 0)

private func epoch(_ index: Int, snore: Double) -> SensorEpoch {
    SensorEpoch(
        timestamp: start.addingTimeInterval(Double(index) * 30),
        motionActivity: 0.02,
        audioLevel: snore > 0 ? 0.5 : 0.1,
        breathingRegularity: 0.7,
        snoreScore: snore
    )
}

@Suite struct SnoreDetectorTests {
    private func events(scores: [Double]) -> [SnoreEvent] {
        var detector = SnoreDetector()
        for (i, s) in scores.enumerated() {
            detector.observe(epoch(i, snore: s))
        }
        return detector.finish()
    }

    @Test func singleEpochIsNotAnEvent() {
        #expect(events(scores: [0, 0, 0.8, 0, 0]).isEmpty)
    }

    @Test func threeConsecutiveEpochsFormOneEvent() {
        let result = events(scores: [0, 0.7, 0.9, 0.6, 0])
        #expect(result.count == 1)
        let event = try! #require(result.first)
        #expect(event.start == start.addingTimeInterval(30))
        #expect(event.end == start.addingTimeInterval(4 * 30))
        #expect(event.peakScore == 0.9)
    }

    @Test func burstsWithSmallGapMerge() {
        // Two bursts separated by a single sub-threshold epoch merge into one.
        let result = events(scores: [0.7, 0.8, 0.1, 0.6, 0.9, 0])
        #expect(result.count == 1)
        #expect(result.first?.peakScore == 0.9)
    }

    @Test func burstsWithLargeGapStaySeparate() {
        let result = events(scores: [0.7, 0.8, 0.1, 0.1, 0.1, 0.6, 0.9, 0])
        #expect(result.count == 2)
    }

    @Test func openEventClosedByFinish() {
        let result = events(scores: [0, 0, 0.6, 0.7, 0.8])
        #expect(result.count == 1)
        #expect(result.first?.end == start.addingTimeInterval(5 * 30))
    }
}
