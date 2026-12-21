import Foundation
import Testing
@testable import SnoregaNidraKit

private let onset = Date(timeIntervalSinceReferenceDate: 0)

private func hypnogram(_ stages: [(SleepStage, minutes: Double)]) -> [HypnogramEntry] {
    var entries: [HypnogramEntry] = []
    var cursor = onset
    for (stage, minutes) in stages {
        entries.append(HypnogramEntry(start: cursor, stage: stage))
        cursor = cursor.addingTimeInterval(minutes * 60)
    }
    return entries
}

@Suite struct SleepScoreTests {
    @Test func greatNightScoresHigh() {
        // 8h with 30% deep, few transitions, no snoring.
        let entries = hypnogram([
            (.light, 60), (.deep, 90), (.light, 90), (.deep, 54), (.light, 186),
        ])
        let wake = onset.addingTimeInterval(8 * 3600)
        let score = SleepScore.compute(
            hypnogram: entries, snoreEvents: [], onset: onset, wake: wake)
        #expect(score >= 90)
    }

    @Test func shortFragmentedSnoryNightScoresLow() {
        // 4h, mostly light, many awakenings, an hour of snoring.
        let entries = hypnogram([
            (.light, 30), (.awake, 10), (.light, 30), (.awake, 10), (.light, 25),
            (.awake, 10), (.light, 30), (.awake, 10), (.light, 25), (.awake, 10),
            (.light, 30), (.awake, 10), (.light, 10),
        ])
        let wake = onset.addingTimeInterval(4 * 3600)
        let snores = [SnoreEvent(
            start: onset.addingTimeInterval(3600),
            end: onset.addingTimeInterval(2 * 3600),
            peakScore: 0.9)]
        let score = SleepScore.compute(
            hypnogram: entries, snoreEvents: snores, onset: onset, wake: wake)
        #expect(score <= 50)
    }

    @Test func neverSleptScoresZero() {
        let score = SleepScore.compute(
            hypnogram: [], snoreEvents: [], onset: nil,
            wake: onset.addingTimeInterval(8 * 3600))
        #expect(score == 0)
    }

    @Test func scoreIsAlwaysInRange() {
        let entries = hypnogram([(.deep, 60.0 * 12)])
        let score = SleepScore.compute(
            hypnogram: entries, snoreEvents: [], onset: onset,
            wake: onset.addingTimeInterval(12 * 3600))
        #expect((0...100).contains(score))
    }
}
