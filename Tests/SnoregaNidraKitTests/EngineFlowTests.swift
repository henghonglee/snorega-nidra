import Foundation
import Testing
@testable import SnoregaNidraKit

/// Hand-fed epoch sequences driving the full state machine.
@Suite struct EngineFlowTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 0)
    /// Target wake 60 min after start: window [45 min, 75 min].
    var config: SleepSessionConfig {
        SleepSessionConfig(targetWakeTime: t0.addingTimeInterval(3600))
    }

    private func epoch(
        _ index: Int,
        motion: Double, audio: Double, breathing: Double,
        snore: Double = 0, battery: Double = 1, charging: Bool = true
    ) -> SensorEpoch {
        SensorEpoch(
            timestamp: t0.addingTimeInterval(Double(index) * 30),
            motionActivity: motion,
            audioLevel: audio,
            breathingRegularity: breathing,
            snoreScore: snore,
            batteryLevel: battery,
            isCharging: charging
        )
    }

    private func restless(_ i: Int) -> SensorEpoch { epoch(i, motion: 0.7, audio: 0.5, breathing: 0.3) }
    private func deepEpoch(_ i: Int) -> SensorEpoch { epoch(i, motion: 0.02, audio: 0.08, breathing: 0.9) }
    private func lightEpoch(_ i: Int) -> SensorEpoch { epoch(i, motion: 0.10, audio: 0.15, breathing: 0.6) }

    @Test func startEmitsNidraAndFailsafe() {
        let engine = SleepSessionEngine(config: config)
        let commands = engine.start(at: t0)
        #expect(commands == [.beginNidra, .scheduleFailsafeAlarm(config.wakeDeadline)])
        #expect(engine.phase == .nidra)
    }

    @Test func happyPathThroughAllPhases() throws {
        let engine = SleepSessionEngine(config: config)
        _ = engine.start(at: t0)

        var all: [EngineCommand] = []
        // 5 restless epochs, then quiet: onset must fire on the 20th quiet epoch.
        for i in 0..<5 { all += engine.ingest(restless(i)) }
        for i in 5..<25 { all += engine.ingest(deepEpoch(i)) }

        #expect(all.contains(.fadeOutNidra(60)))
        #expect(all.contains(.beginMonitoring))
        #expect(engine.phase == .monitoring)

        // Deep sleep until the window opens (epoch 90), then light sleep.
        for i in 25..<90 { all += engine.ingest(deepEpoch(i)) }
        #expect(!all.contains(.startWakeSequence(.lightSleepInWindow)))

        var wakeIndex: Int?
        for i in 90..<130 {
            let commands = engine.ingest(lightEpoch(i))
            all += commands
            if commands.contains(.startWakeSequence(.lightSleepInWindow)), wakeIndex == nil {
                wakeIndex = i
            }
        }
        let firedAt = try #require(wakeIndex)
        // Fires inside the window, before the deadline (epoch 150).
        #expect(firedAt >= 90 && firedAt < 150)
        #expect(engine.phase == .waking)

        let wakeTime = t0.addingTimeInterval(Double(firedAt + 6) * 30)
        let final = engine.acknowledgeWake(at: wakeTime)
        #expect(final.first == .cancelFailsafeAlarm)
        #expect(engine.phase == .completed)

        guard case let .completeSession(report)? = final.last else {
            Issue.record("expected completeSession, got \(final)")
            return
        }
        // Onset = the epoch that completed the 20-epoch quiet run (index 24).
        #expect(report.sleepOnset == t0.addingTimeInterval(24 * 30))
        #expect(report.wakeReason == .lightSleepInWindow)
        #expect(report.wakeTime == wakeTime)
        #expect(!report.hypnogram.isEmpty)
        #expect((0...100).contains(report.score))

        // Each one-shot command emitted exactly once.
        for command in [EngineCommand.beginMonitoring, .fadeOutNidra(60)] {
            #expect(all.filter { $0 == command }.count == 1)
        }
    }

    @Test func deepSleeperIsForcedAwakeAtDeadline() {
        let engine = SleepSessionEngine(config: config)
        _ = engine.start(at: t0)
        var wake: (index: Int, reason: WakeReason)?
        for i in 0..<160 {
            for command in engine.ingest(deepEpoch(i)) {
                if case let .startWakeSequence(reason) = command, wake == nil {
                    wake = (i, reason)
                }
            }
        }
        // Deadline is 75 min = end of epoch 149.
        #expect(wake?.reason == .windowDeadline)
        #expect(wake?.index == 149)
    }

    @Test func neverFallsAsleepStillWakesAtDeadline() {
        let engine = SleepSessionEngine(config: config)
        _ = engine.start(at: t0)
        var reasons: [WakeReason] = []
        for i in 0..<160 {
            for command in engine.ingest(restless(i)) {
                if case let .startWakeSequence(reason) = command { reasons.append(reason) }
            }
        }
        #expect(reasons == [.windowDeadline])
        let final = engine.acknowledgeWake(at: t0.addingTimeInterval(4500))
        guard case let .completeSession(report)? = final.last else {
            Issue.record("expected completeSession")
            return
        }
        #expect(report.sleepOnset == nil)
        #expect(report.score == 0)
    }

    @Test func lowBatteryDuringNidraSoundsAlarmOnce() {
        let engine = SleepSessionEngine(config: config)
        _ = engine.start(at: t0)
        var alarms = 0
        for i in 0..<10 {
            let e = epoch(i, motion: 0.7, audio: 0.5, breathing: 0.3, battery: 0.05, charging: false)
            alarms += engine.ingest(e).filter { $0 == .soundBatteryAlarm }.count
        }
        #expect(alarms == 1)
        #expect(engine.phase == .nidra)  // alarm does not hijack the session
    }

    @Test func snoringShowsUpInReport() {
        let engine = SleepSessionEngine(config: config)
        _ = engine.start(at: t0)
        for i in 0..<25 { _ = engine.ingest(deepEpoch(i)) }
        // Snoring for 10 epochs mid-sleep.
        for i in 25..<35 {
            _ = engine.ingest(epoch(i, motion: 0.03, audio: 0.55, breathing: 0.7, snore: 0.8))
        }
        for i in 35..<90 { _ = engine.ingest(deepEpoch(i)) }
        for i in 90..<130 { _ = engine.ingest(lightEpoch(i)) }
        let final = engine.acknowledgeWake(at: t0.addingTimeInterval(3600))
        guard case let .completeSession(report)? = final.last else {
            Issue.record("expected completeSession")
            return
        }
        #expect(report.snoreEvents.count == 1)
        #expect(report.snoreEvents.first?.start == t0.addingTimeInterval(25 * 30))
    }

    @Test func abortCompletesWithUserAbort() {
        let engine = SleepSessionEngine(config: config)
        _ = engine.start(at: t0)
        let final = engine.abort(at: t0.addingTimeInterval(600))
        #expect(final.first == .cancelFailsafeAlarm)
        guard case let .completeSession(report)? = final.last else {
            Issue.record("expected completeSession")
            return
        }
        #expect(report.wakeReason == .userAbort)
        #expect(engine.phase == .completed)
    }

    @Test func skipNidraJumpsStraightToMonitoring() {
        let engine = SleepSessionEngine(config: config)
        _ = engine.start(at: t0)
        let commands = engine.skipNidra(at: t0.addingTimeInterval(300))
        #expect(commands == [.fadeOutNidra(60), .beginMonitoring])
        #expect(engine.phase == .monitoring)
    }
}
