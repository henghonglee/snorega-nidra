import Foundation

/// Aggregate history values for the current fourteen-night window.
struct HistoryDigest {
    let nightCount: Int
    let averageScore: Int?
    let averageAsleepDuration: TimeInterval?
    let averageSnoreDuration: TimeInterval?
    let sparklineScores: [Int]
    let delta: Int?

    init(summaries: [NightSummary]) {
        let newestFirst = summaries.sorted { $0.wakeDate > $1.wakeDate }
        let current = Array(newestFirst.prefix(14))
        let previous = Array(newestFirst.dropFirst(14).prefix(14))

        nightCount = current.count
        averageScore = Self.average(current.map(\.score)).map { Int($0.rounded()) }
        averageAsleepDuration = Self.average(current.compactMap(\.asleepDuration))
        averageSnoreDuration = Self.average(current.compactMap(\.snoreDuration))
        sparklineScores = current.reversed().map(\.score)

        if let currentAverage = Self.average(current.map(\.score)),
           let previousAverage = Self.average(previous.map(\.score)) {
            delta = Int((currentAverage - previousAverage).rounded())
        } else {
            delta = nil
        }
    }

    private static func average(_ values: [Int]) -> Double? {
        guard !values.isEmpty else { return nil }
        return Double(values.reduce(0, +)) / Double(values.count)
    }

    private static func average(_ values: [TimeInterval]) -> TimeInterval? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }
}
