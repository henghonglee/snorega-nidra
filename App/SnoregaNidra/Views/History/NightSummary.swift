import Foundation
import SnoregaNidraKit
import SwiftData

/// Decoded-once presentation data for one persisted night.
struct NightSummary: Identifiable {
    let id: PersistentIdentifier
    let wakeDate: Date
    let score: Int
    let asleepDuration: TimeInterval?
    let deepDuration: TimeInterval?
    let lightDuration: TimeInterval?
    let awakeDuration: TimeInterval?
    let deepFraction: Double?
    let snoreDuration: TimeInterval?
    let snoreEpisodeCount: Int?
    let transitionCount: Int?
    let onset: Date?
    let wakeReason: WakeReason?
    let report: SleepSessionReport?

    init(record: SessionRecord) {
        id = record.persistentModelID
        score = record.score

        let report = record.report
        self.report = report
        wakeDate = report?.wakeTime ?? record.wakeTime
        onset = report?.sleepOnset
        wakeReason = report?.wakeReason

        guard let report else {
            asleepDuration = nil
            deepDuration = nil
            lightDuration = nil
            awakeDuration = nil
            deepFraction = nil
            snoreDuration = nil
            snoreEpisodeCount = nil
            transitionCount = nil
            return
        }

        var deep = 0.0
        var light = 0.0
        var awake = 0.0
        for (index, entry) in report.hypnogram.enumerated() {
            let end = index + 1 < report.hypnogram.count
                ? report.hypnogram[index + 1].start
                : report.wakeTime
            let duration = max(0, end.timeIntervalSince(entry.start))
            switch entry.stage {
            case .deep: deep += duration
            case .light: light += duration
            case .awake: awake += duration
            }
        }

        let asleep = deep + light

        deepDuration = deep
        lightDuration = light
        awakeDuration = awake
        asleepDuration = report.sleepOnset == nil ? nil : asleep
        deepFraction = report.sleepOnset != nil && asleep > 0 ? deep / asleep : nil
        snoreDuration = report.totalSnoreDuration
        snoreEpisodeCount = report.snoreEvents.count
        transitionCount = max(0, report.hypnogram.count - 1)
    }

    static func durationLabel(_ duration: TimeInterval?) -> String {
        guard let duration, duration.isFinite, duration >= 0 else { return "—" }
        let minutes = Int((duration / 60).rounded())
        let hours = minutes / 60
        let remainder = minutes % 60
        return hours > 0 ? "\(hours)h \(remainder)m" : "\(remainder)m"
    }

    static func percentageLabel(_ fraction: Double?) -> String {
        guard let fraction, fraction.isFinite else { return "—" }
        return "\(Int((fraction * 100).rounded()))%"
    }

    var wakeReasonLabel: String? {
        guard let wakeReason else { return nil }
        switch wakeReason {
        case .lightSleepInWindow: return "woken gently in light sleep"
        case .windowDeadline: return "woken at the window's edge"
        case .batteryCritical: return "battery alarm"
        case .userAbort: return "session ended early"
        }
    }
}

struct HistoryRecordCacheKey: Equatable {
    let id: PersistentIdentifier
    let wakeTime: Date
    let score: Int
    let reportData: Data
}
