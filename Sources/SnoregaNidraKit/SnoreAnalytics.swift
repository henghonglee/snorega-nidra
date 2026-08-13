import Foundation

/// Broad parts of a sleep window used to show when snoring tends to surface.
public enum SnorePeriod: String, CaseIterable, Hashable, Sendable {
    case early
    case middle
    case late
}

/// Snoring measurements derived from one completed night.
public struct SnoreNightInsight: Sendable, Equatable {
    public let wakeTime: Date
    public let asleepDuration: TimeInterval?
    public let snoreDuration: TimeInterval
    public let episodeCount: Int
    public let longestEpisodeDuration: TimeInterval
    public let earlyDuration: TimeInterval
    public let middleDuration: TimeInterval
    public let lateDuration: TimeInterval

    public init(report: SleepSessionReport) {
        wakeTime = report.wakeTime
        asleepDuration = Self.asleepDuration(in: report)

        let events = report.snoreEvents.filter { $0.end > $0.start }
        snoreDuration = events.reduce(0) { $0 + $1.duration }
        episodeCount = events.count
        longestEpisodeDuration = events.map(\.duration).max() ?? 0

        // Snoring can be detected before the stillness model confirms onset,
        // so timing uses the full recorded night rather than dropping those events.
        let windowStart = report.startedAt
        // Favor observed event bounds if a compressed/imported report has an
        // inconsistent wall-clock wake time.
        let windowEnd = max(report.wakeTime, events.map(\.end).max() ?? report.wakeTime)
        let windowDuration = max(0, windowEnd.timeIntervalSince(windowStart))
        guard windowDuration > 0 else {
            earlyDuration = 0
            middleDuration = 0
            lateDuration = 0
            return
        }

        let firstBoundary = windowStart.addingTimeInterval(windowDuration / 3)
        let secondBoundary = windowStart.addingTimeInterval(windowDuration * 2 / 3)
        earlyDuration = Self.overlap(of: events, from: windowStart, to: firstBoundary)
        middleDuration = Self.overlap(of: events, from: firstBoundary, to: secondBoundary)
        lateDuration = Self.overlap(of: events, from: secondBoundary, to: windowEnd)
    }

    /// Fraction of estimated asleep time spent snoring, when sleep was detected.
    public var snoreFraction: Double? {
        guard let asleepDuration, asleepDuration > 0 else { return nil }
        return min(1, snoreDuration / asleepDuration)
    }

    public func duration(in period: SnorePeriod) -> TimeInterval {
        switch period {
        case .early: earlyDuration
        case .middle: middleDuration
        case .late: lateDuration
        }
    }

    private static func asleepDuration(in report: SleepSessionReport) -> TimeInterval? {
        guard report.sleepOnset != nil else { return nil }
        var duration = 0.0
        for (index, entry) in report.hypnogram.enumerated() where entry.stage != .awake {
            let end = index + 1 < report.hypnogram.count
                ? report.hypnogram[index + 1].start
                : report.wakeTime
            duration += max(0, end.timeIntervalSince(entry.start))
        }
        return duration > 0 ? duration : nil
    }

    private static func overlap(
        of events: [SnoreEvent],
        from rangeStart: Date,
        to rangeEnd: Date
    ) -> TimeInterval {
        events.reduce(0) { total, event in
            let start = max(event.start, rangeStart)
            let end = min(event.end, rangeEnd)
            return total + max(0, end.timeIntervalSince(start))
        }
    }
}

/// A bounded multi-night digest suitable for a snoring analytics dashboard.
public struct SnoreAnalyticsDigest: Sendable, Equatable {
    public let nights: [SnoreNightInsight]
    public let averageSnoreDuration: TimeInterval
    public let averageEpisodeCount: Double
    public let episodesPerAsleepHour: Double?
    public let snoreFreeNightCount: Int
    public let longestEpisodeDuration: TimeInterval
    public let earlyDuration: TimeInterval
    public let middleDuration: TimeInterval
    public let lateDuration: TimeInterval
    /// Recent seven-night average minus the preceding seven-night average.
    public let recentBurdenDelta: Double?

    public init(reports: [SleepSessionReport], limit: Int = 14) {
        let selected = reports
            .sorted { $0.wakeTime > $1.wakeTime }
            .prefix(max(0, limit))
            .map { SnoreNightInsight(report: $0) }
        nights = selected

        let divisor = Double(selected.count)
        let totalSnoreDuration = selected.reduce(0) { $0 + $1.snoreDuration }
        let totalEpisodes = selected.reduce(0) { $0 + $1.episodeCount }
        averageSnoreDuration = divisor > 0 ? totalSnoreDuration / divisor : 0
        averageEpisodeCount = divisor > 0 ? Double(totalEpisodes) / divisor : 0
        snoreFreeNightCount = selected.filter { $0.episodeCount == 0 }.count
        longestEpisodeDuration = selected.map(\.longestEpisodeDuration).max() ?? 0

        let totalAsleepDuration = selected.compactMap(\.asleepDuration).reduce(0, +)
        episodesPerAsleepHour = totalAsleepDuration > 0
            ? Double(totalEpisodes) / (totalAsleepDuration / 3_600)
            : nil

        earlyDuration = selected.reduce(0) { $0 + $1.earlyDuration }
        middleDuration = selected.reduce(0) { $0 + $1.middleDuration }
        lateDuration = selected.reduce(0) { $0 + $1.lateDuration }

        let recent = selected.prefix(7).compactMap(\.snoreFraction)
        let prior = selected.dropFirst(7).prefix(7).compactMap(\.snoreFraction)
        if let recentAverage = Self.average(recent), let priorAverage = Self.average(prior) {
            recentBurdenDelta = recentAverage - priorAverage
        } else {
            recentBurdenDelta = nil
        }
    }

    public var totalPeriodDuration: TimeInterval {
        earlyDuration + middleDuration + lateDuration
    }

    public var mostActivePeriod: SnorePeriod? {
        guard totalPeriodDuration > 0 else { return nil }
        return SnorePeriod.allCases.max { duration(in: $0) < duration(in: $1) }
    }

    public func duration(in period: SnorePeriod) -> TimeInterval {
        switch period {
        case .early: earlyDuration
        case .middle: middleDuration
        case .late: lateDuration
        }
    }

    private static func average(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }
}
