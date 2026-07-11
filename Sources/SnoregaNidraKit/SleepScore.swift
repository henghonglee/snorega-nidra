import Foundation

/// 0–100 sleep quality score:
///   up to 40 for asleep duration (7.5 h = full credit),
///   up to 30 for deep-sleep fraction (25% = full credit),
///   up to 20 for continuity (≤8 stage transitions = full credit),
///   minus up to 10 for snoring (1 point per 6 minutes).
public enum SleepScore {
    public static func compute(
        hypnogram: [HypnogramEntry],
        snoreEvents: [SnoreEvent],
        onset: Date?,
        wake: Date
    ) -> Int {
        guard onset != nil, !hypnogram.isEmpty else { return 0 }

        var asleepSeconds = 0.0
        var deepSeconds = 0.0
        for (index, entry) in hypnogram.enumerated() {
            let end = index + 1 < hypnogram.count ? hypnogram[index + 1].start : wake
            let seconds = max(0, end.timeIntervalSince(entry.start))
            if entry.stage != .awake { asleepSeconds += seconds }
            if entry.stage == .deep { deepSeconds += seconds }
        }
        guard asleepSeconds > 0 else { return 0 }

        let durationPoints = 40.0 * min(1, asleepSeconds / (7.5 * 3600))
        let deepFraction = deepSeconds / asleepSeconds
        let depthPoints = 30.0 * min(1, deepFraction / 0.25)
        let transitions = Double(hypnogram.count - 1)
        let continuityPoints = 20.0 * min(1, max(0, 1 - (transitions - 8) / 20))
        let snoreMinutes = snoreEvents.reduce(0.0) { $0 + $1.duration } / 60
        let snorePenalty = min(10, snoreMinutes / 6)

        let total = durationPoints + depthPoints + continuityPoints - snorePenalty
        return Int(max(0, min(100, total.rounded())))
    }
}
