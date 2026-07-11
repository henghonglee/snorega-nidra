import Foundation

/// Platform-free description of a HealthKit sleepAnalysis sample. The app
/// layer converts these to HKCategorySample; keeping the mapping pure lets the
/// simulator assert exactly what a night would export.
public enum HealthSampleKind: String, Codable, Sendable {
    case inBed, asleepCore, asleepDeep, awake
}

public struct HealthSample: Equatable, Codable, Sendable {
    public var kind: HealthSampleKind
    public var start: Date
    public var end: Date

    public init(kind: HealthSampleKind, start: Date, end: Date) {
        self.kind = kind
        self.start = start
        self.end = end
    }
}

public enum HealthKitMapping {
    /// One `.inBed` sample spanning the whole session, plus one sample per
    /// contiguous stage run (adjacent equal stages merged). Our honest 3-stage
    /// model maps light → asleepCore and deep → asleepDeep; no REM is claimed.
    public static func samples(for report: SleepSessionReport) -> [HealthSample] {
        var samples = [HealthSample(kind: .inBed, start: report.startedAt, end: report.wakeTime)]

        var runStart: Date?
        var runStage: SleepStage?
        for entry in report.hypnogram {
            if entry.stage != runStage {
                if let start = runStart, let stage = runStage, start < entry.start {
                    samples.append(HealthSample(kind: kind(for: stage), start: start, end: entry.start))
                }
                runStart = entry.start
                runStage = entry.stage
            }
        }
        if let start = runStart, let stage = runStage, start < report.wakeTime {
            samples.append(HealthSample(kind: kind(for: stage), start: start, end: report.wakeTime))
        }
        return samples
    }

    private static func kind(for stage: SleepStage) -> HealthSampleKind {
        switch stage {
        case .awake: .awake
        case .light: .asleepCore
        case .deep: .asleepDeep
        }
    }
}
