import Foundation

/// The heart of the app: a pull-based state machine that walks a session
/// through nidra → monitoring → waking → completed. It owns no clocks and no
/// sensors — callers feed `SensorEpoch`s and execute the returned commands —
/// which is what lets a whole night run in milliseconds under test.
public final class SleepSessionEngine {
    public private(set) var phase: SleepPhase = .idle

    private let config: SleepSessionConfig
    private var onsetDetector = OnsetDetector()
    private var classifier = StageClassifier()
    private var snoreDetector = SnoreDetector()
    private var batteryGuard = BatteryGuard()
    private let wakeScheduler = WakeScheduler()

    private var startedAt: Date?
    private var sleepOnset: Date?
    private var hypnogram: [HypnogramEntry] = []
    private var wakeReason: WakeReason?

    public init(config: SleepSessionConfig) {
        self.config = config
    }

    /// Begin the session: nidra playback starts and the fail-safe alarm is
    /// scheduled for the wake deadline immediately, so even an app death
    /// during the night cannot silence the morning alarm.
    public func start(at time: Date) -> [EngineCommand] {
        guard phase == .idle else { return [] }
        phase = .nidra
        startedAt = time
        return [.beginNidra, .scheduleFailsafeAlarm(config.wakeDeadline)]
    }

    /// User says they're already drifting off: treat as manual sleep onset.
    public func skipNidra(at time: Date) -> [EngineCommand] {
        guard phase == .nidra else { return [] }
        sleepOnset = time
        phase = .monitoring
        return [.fadeOutNidra(config.nidraFadeDuration), .beginMonitoring]
    }

    public func ingest(_ epoch: SensorEpoch) -> [EngineCommand] {
        var commands: [EngineCommand] = []

        if phase == .nidra || phase == .monitoring,
           batteryGuard.check(epoch, config: config) {
            commands.append(.soundBatteryAlarm)
        }

        switch phase {
        case .nidra:
            if onsetDetector.observe(epoch, config: config) {
                sleepOnset = epoch.timestamp
                phase = .monitoring
                commands += [.fadeOutNidra(config.nidraFadeDuration), .beginMonitoring]
            } else if epoch.endTimestamp >= config.wakeDeadline {
                // Never fell asleep; the deadline still holds.
                wakeReason = .windowDeadline
                phase = .waking
                commands.append(.startWakeSequence(.windowDeadline))
            }

        case .monitoring:
            let stage = classifier.classify(epoch, config: config)
            if hypnogram.last?.stage != stage {
                hypnogram.append(HypnogramEntry(start: epoch.timestamp, stage: stage))
            }
            snoreDetector.observe(epoch)
            if let reason = wakeScheduler.decision(
                stage: stage, at: epoch.endTimestamp, config: config) {
                wakeReason = reason
                phase = .waking
                commands.append(.startWakeSequence(reason))
            }

        case .waking:
            // Keep the record complete while the wake ramp plays.
            let stage = classifier.classify(epoch, config: config)
            if hypnogram.last?.stage != stage {
                hypnogram.append(HypnogramEntry(start: epoch.timestamp, stage: stage))
            }
            snoreDetector.observe(epoch)

        case .idle, .completed:
            break
        }
        return commands
    }

    /// User dismissed the wake screen — the session is over.
    public func acknowledgeWake(at time: Date) -> [EngineCommand] {
        guard phase == .waking else { return [] }
        return complete(at: time, reason: wakeReason ?? .windowDeadline)
    }

    /// User ended the session early from any phase.
    public func abort(at time: Date) -> [EngineCommand] {
        guard phase != .completed, phase != .idle else { return [] }
        return complete(at: time, reason: .userAbort)
    }

    private func complete(at time: Date, reason: WakeReason) -> [EngineCommand] {
        phase = .completed
        let snoreEvents = snoreDetector.finish()
        let report = SleepSessionReport(
            startedAt: startedAt ?? time,
            sleepOnset: sleepOnset,
            wakeTime: time,
            wakeReason: reason,
            hypnogram: hypnogram,
            snoreEvents: snoreEvents,
            score: SleepScore.compute(
                hypnogram: hypnogram,
                snoreEvents: snoreEvents,
                onset: sleepOnset,
                wake: time
            )
        )
        return [.cancelFailsafeAlarm, .completeSession(report)]
    }
}
