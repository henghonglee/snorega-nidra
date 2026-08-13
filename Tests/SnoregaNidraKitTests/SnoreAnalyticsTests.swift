import Foundation
import Testing
@testable import SnoregaNidraKit

@Suite struct SnoreAnalyticsTests {
    @Test func aggregatesNightlyBurdenAndTiming() {
        let start = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let report = makeReport(
            start: start,
            events: [
                SnoreEvent(start: start.addingTimeInterval(600), end: start.addingTimeInterval(660), peakScore: 0.7),
                SnoreEvent(start: start.addingTimeInterval(8_000), end: start.addingTimeInterval(8_120), peakScore: 0.8),
                SnoreEvent(start: start.addingTimeInterval(16_000), end: start.addingTimeInterval(16_180), peakScore: 0.9),
            ])

        let digest = SnoreAnalyticsDigest(reports: [report])

        #expect(digest.nights.count == 1)
        #expect(digest.averageSnoreDuration == 360)
        #expect(digest.averageEpisodeCount == 3)
        #expect(digest.longestEpisodeDuration == 180)
        #expect(digest.earlyDuration == 60)
        #expect(digest.middleDuration == 120)
        #expect(digest.lateDuration == 180)
        #expect(digest.mostActivePeriod == .late)
        #expect(abs((digest.episodesPerAsleepHour ?? 0) - 0.5) < 0.0001)
        #expect(abs((digest.nights[0].snoreFraction ?? 0) - (1.0 / 60.0)) < 0.0001)
    }

    @Test func comparesRecentSevenNightsWithPriorSeven() {
        let base = Date(timeIntervalSinceReferenceDate: 2_000_000)
        let reports = (0..<14).map { index in
            let start = base.addingTimeInterval(Double(index) * 86_400)
            let duration: TimeInterval = index >= 7 ? 60 : 600
            return makeReport(
                start: start,
                events: [SnoreEvent(
                    start: start.addingTimeInterval(1_000),
                    end: start.addingTimeInterval(1_000 + duration),
                    peakScore: 0.8)])
        }

        let digest = SnoreAnalyticsDigest(reports: reports)

        #expect(digest.nights.count == 14)
        #expect((digest.recentBurdenDelta ?? 0) < 0)
        #expect(abs((digest.recentBurdenDelta ?? 0) - (-540.0 / 21_600.0)) < 0.0001)
    }

    @Test func handlesSnoreFreeAndUndetectedSleep() {
        let start = Date(timeIntervalSinceReferenceDate: 3_000_000)
        var report = makeReport(start: start, events: [])
        report.sleepOnset = nil
        report.hypnogram = []

        let digest = SnoreAnalyticsDigest(reports: [report])

        #expect(digest.snoreFreeNightCount == 1)
        #expect(digest.averageSnoreDuration == 0)
        #expect(digest.episodesPerAsleepHour == nil)
        #expect(digest.nights[0].snoreFraction == nil)
        #expect(digest.mostActivePeriod == nil)
    }

    @Test func placesSnoringThatPrecedesDetectedOnset() {
        let start = Date(timeIntervalSinceReferenceDate: 4_000_000)
        var report = makeReport(
            start: start,
            events: [SnoreEvent(
                start: start.addingTimeInterval(60),
                end: start.addingTimeInterval(180),
                peakScore: 0.8)])
        report.sleepOnset = start.addingTimeInterval(10 * 60)

        let night = SnoreNightInsight(report: report)

        #expect(night.snoreDuration == 120)
        #expect(night.earlyDuration == 120)
        #expect(night.middleDuration == 0)
        #expect(night.lateDuration == 0)
    }

    @Test func observedEventBoundsSurviveInconsistentWakeTime() {
        let start = Date(timeIntervalSinceReferenceDate: 5_000_000)
        var report = makeReport(
            start: start,
            events: [SnoreEvent(
                start: start.addingTimeInterval(60),
                end: start.addingTimeInterval(180),
                peakScore: 0.8)])
        report.wakeTime = start.addingTimeInterval(30)

        let night = SnoreNightInsight(report: report)

        #expect(night.earlyDuration + night.middleDuration + night.lateDuration == 120)
    }

    private func makeReport(start: Date, events: [SnoreEvent]) -> SleepSessionReport {
        SleepSessionReport(
            startedAt: start,
            sleepOnset: start,
            wakeTime: start.addingTimeInterval(6 * 3_600),
            wakeReason: .windowDeadline,
            hypnogram: [HypnogramEntry(start: start, stage: .deep)],
            snoreEvents: events,
            score: 80)
    }
}
