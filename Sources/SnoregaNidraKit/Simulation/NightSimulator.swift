import Foundation

/// Everything a simulated night produced: the report, every command with its
/// timestamp, the phase timeline, and a human-readable ASCII hypnogram.
public struct SimulationResult: Sendable {
    public var report: SleepSessionReport?
    public var commands: [(time: Date, command: EngineCommand)]
    public var phaseTimeline: [(time: Date, phase: SleepPhase)]
    public var asciiHypnogram: String

    public func commandTimes(matching predicate: (EngineCommand) -> Bool) -> [Date] {
        commands.filter { predicate($0.command) }.map(\.time)
    }
}

/// Drives a `SleepSessionEngine` through a scripted night on a virtual clock —
/// a full 8-hour session runs in milliseconds. This is the testing framework's
/// core: the same engine the app ships, fed by scripted sensors instead of
/// real ones.
public enum NightSimulator {
    public static func run(
        scenario: NightScenario,
        config: SleepSessionConfig,
        autoAcknowledgeWake: Bool = true
    ) -> SimulationResult {
        let engine = SleepSessionEngine(config: config)
        var commands: [(time: Date, command: EngineCommand)] = []
        var timeline: [(time: Date, phase: SleepPhase)] = [(scenario.start, engine.phase)]
        var report: SleepSessionReport?

        func record(_ newCommands: [EngineCommand], at time: Date) {
            for command in newCommands {
                commands.append((time, command))
                if case let .completeSession(r) = command { report = r }
            }
            if timeline.last?.phase != engine.phase {
                timeline.append((time, engine.phase))
            }
        }

        record(engine.start(at: scenario.start), at: scenario.start)

        for epoch in scenario.epochs(config: config) {
            let wasWaking = engine.phase == .waking
            record(engine.ingest(epoch), at: epoch.endTimestamp)
            if autoAcknowledgeWake, !wasWaking, engine.phase == .waking {
                // The simulated user stirs and dismisses the alarm at the
                // end of the wake ramp epoch.
                record(engine.acknowledgeWake(at: epoch.endTimestamp), at: epoch.endTimestamp)
                break
            }
        }

        // Session never reached wake (scenario ended early): abort for a report.
        if report == nil {
            let end = scenario.start.addingTimeInterval(scenario.duration)
            record(engine.abort(at: end), at: end)
        }

        return SimulationResult(
            report: report,
            commands: commands,
            phaseTimeline: timeline,
            asciiHypnogram: report.map(Self.asciiHypnogram(for:)) ?? ""
        )
    }

    /// One character per 10 minutes: W = awake, l = light, D = deep, with a
    /// second row marking snoring (s) under the corresponding slots.
    public static func asciiHypnogram(for report: SleepSessionReport) -> String {
        guard let first = report.hypnogram.first else { return "(no sleep recorded)" }
        let slot: TimeInterval = 600
        let end = report.wakeTime
        var stages = ""
        var snores = ""
        var cursor = first.start
        while cursor < end {
            let slotEnd = cursor.addingTimeInterval(slot)
            let stage = stageAt(cursor, in: report)
            stages.append(stage == .awake ? "W" : stage == .light ? "l" : "D")
            let snoring = report.snoreEvents.contains { $0.start < slotEnd && $0.end > cursor }
            snores.append(snoring ? "s" : ".")
            cursor = slotEnd
        }
        return stages + "\n" + snores
    }

    private static func stageAt(_ time: Date, in report: SleepSessionReport) -> SleepStage {
        var current: SleepStage = .awake
        for entry in report.hypnogram where entry.start <= time {
            current = entry.stage
        }
        return current
    }
}
