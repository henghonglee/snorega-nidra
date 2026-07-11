import Foundation
import Testing
@testable import SnoregaNidraKit

@Suite struct HealthKitMappingTests {
    let startedAt = Date(timeIntervalSinceReferenceDate: 0)

    private func minutes(_ m: Double) -> Date { startedAt.addingTimeInterval(m * 60) }

    @Test func mapsHypnogramRunsToMergedSamples() {
        // W(10) l(20) D(30) l(15): awake run, then core, deep, core.
        let report = SleepSessionReport(
            startedAt: startedAt,
            sleepOnset: minutes(10),
            wakeTime: minutes(75),
            wakeReason: .lightSleepInWindow,
            hypnogram: [
                HypnogramEntry(start: minutes(0), stage: .awake),
                HypnogramEntry(start: minutes(10), stage: .light),
                HypnogramEntry(start: minutes(30), stage: .light),
                HypnogramEntry(start: minutes(30), stage: .deep),
                HypnogramEntry(start: minutes(60), stage: .light),
            ],
            snoreEvents: [],
            score: 80
        )
        let samples = HealthKitMapping.samples(for: report)

        #expect(samples.first == HealthSample(kind: .inBed, start: minutes(0), end: minutes(75)))
        let stages = Array(samples.dropFirst())
        #expect(stages == [
            HealthSample(kind: .awake, start: minutes(0), end: minutes(10)),
            HealthSample(kind: .asleepCore, start: minutes(10), end: minutes(30)),
            HealthSample(kind: .asleepDeep, start: minutes(30), end: minutes(60)),
            HealthSample(kind: .asleepCore, start: minutes(60), end: minutes(75)),
        ])
    }

    @Test func emptyHypnogramYieldsOnlyInBed() {
        let report = SleepSessionReport(
            startedAt: startedAt,
            sleepOnset: nil,
            wakeTime: minutes(60),
            wakeReason: .userAbort,
            hypnogram: [],
            snoreEvents: [],
            score: 0
        )
        let samples = HealthKitMapping.samples(for: report)
        #expect(samples == [HealthSample(kind: .inBed, start: minutes(0), end: minutes(60))])
    }
}
