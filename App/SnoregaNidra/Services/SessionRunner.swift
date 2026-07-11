import AVFoundation
import Foundation
import SnoregaNidraKit
import SwiftUI
import UIKit

/// Owns the `SleepSessionEngine` for one night and executes every command it
/// emits: audio fades, the wake ramp, fail-safe notifications, haptics.
/// In `-simulatedNight` mode the live sensors are replaced by a scripted
/// scenario whose epochs arrive every 40 ms, so the whole night plays out in
/// about half a minute — this is what the UI smoke test drives.
@MainActor @Observable
final class SessionRunner {
    private(set) var phase: SleepPhase = .idle
    private(set) var currentNarration = ""
    private(set) var dawnProgress: Double = 0
    private(set) var batteryAlarmActive = false
    private(set) var report: SleepSessionReport?
    private(set) var reportSaved = false

    let source: NidraSource
    let youtubeURL: String
    let config: SleepSessionConfig

    private let engine: SleepSessionEngine
    private let simulated: Bool
    private let narrator = NidraNarrator()
    private let wavePlayer = WavePlayer()
    private let failsafe = NotificationFailsafe()
    private var aggregator: LiveEpochAggregator?
    private var simulationTask: Task<Void, Never>?
    private var wakeRampTask: Task<Void, Never>?

    init(config: SleepSessionConfig, source: NidraSource, youtubeURL: String, simulated: Bool) {
        self.config = config
        self.source = source
        self.youtubeURL = youtubeURL
        self.simulated = simulated
        engine = SleepSessionEngine(config: config)
    }

    func start() {
        UIApplication.shared.isIdleTimerDisabled = true
        if !simulated {
            configureAudioSession()
            AVAudioApplication.requestRecordPermission { _ in }
        }
        execute(engine.start(at: Date()))
        simulated ? startSimulatedSensors() : startLiveSensors()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(
            .playAndRecord,
            mode: .default,
            options: [.defaultToSpeaker, .allowBluetoothHFP, .mixWithOthers])
        try? session.setActive(true)
    }

    private func startLiveSensors() {
        let aggregator = LiveEpochAggregator()
        aggregator.onEpoch = { [weak self] epoch in
            guard let self else { return }
            execute(engine.ingest(epoch))
        }
        aggregator.start(epochDuration: config.epochDuration)
        self.aggregator = aggregator
    }

    /// Scripted night for UI tests: restless start, sleep, one snore bout,
    /// light sleep through the window — compressed to ~35 s of wall clock.
    private func startSimulatedSensors() {
        let scenario = NightScenario(
            start: Date(),
            segments: [
                .restless(minutes: 15),
                .still(minutes: 12),
                .sleep(.light, minutes: 60),
                .sleep(.deep, minutes: 120),
                .snoring(minutes: 20, intensity: 0.8),
                .sleep(.deep, minutes: 90),
                .sleep(.light, minutes: 120),
            ],
            seed: 42)
        let epochs = scenario.epochs(config: config)
        simulationTask = Task { [weak self] in
            for epoch in epochs {
                guard let self, !Task.isCancelled, phase != .completed else { return }
                execute(engine.ingest(epoch))
                try? await Task.sleep(for: .milliseconds(40))
            }
        }
    }

    private func execute(_ commands: [EngineCommand]) {
        for command in commands {
            switch command {
            case .beginNidra:
                phase = .nidra
                if source == .inApp {
                    wavePlayer.start(volume: 0.35)
                    narrator.onLineChange = { [weak self] line in
                        self?.currentNarration = line
                    }
                    if !simulated { narrator.start() }
                }

            case let .scheduleFailsafeAlarm(date):
                failsafe.schedule(at: date)

            case let .fadeOutNidra(duration):
                narrator.fadeOut()
                wavePlayer.fadeOutAndStop(over: simulated ? 1 : duration)

            case .beginMonitoring:
                phase = .monitoring

            case .startWakeSequence:
                phase = .waking
                startWakeRamp()

            case .soundBatteryAlarm:
                batteryAlarmActive = true
                wavePlayer.startBatteryAlarm()

            case .cancelFailsafeAlarm:
                failsafe.cancel()

            case let .completeSession(finished):
                report = finished
                phase = .completed
                UIApplication.shared.isIdleTimerDisabled = false
            }
        }
    }

    /// Soft wake: waves fade in from silence over ~3 minutes while the screen
    /// warms from night indigo to dawn; gentle haptics join after 90 s.
    private func startWakeRamp() {
        let rampSeconds: Double = simulated ? 3 : 180
        wavePlayer.start(volume: 0.02)
        wavePlayer.setVolume(0.7, over: rampSeconds)
        wakeRampTask = Task { [weak self] in
            let steps = 60
            for step in 1...steps {
                guard let self, !Task.isCancelled else { return }
                try? await Task.sleep(for: .seconds(rampSeconds / Double(steps)))
                withAnimation(.easeInOut(duration: rampSeconds / Double(steps))) {
                    self.dawnProgress = Double(step) / Double(steps)
                }
                if !simulated, step == steps / 2 {
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                }
            }
        }
    }

    func markReportSaved() { reportSaved = true }

    /// User dismissed the wake screen.
    func acknowledgeWake() {
        execute(engine.acknowledgeWake(at: Date()))
        wavePlayer.fadeOutAndStop(over: 2)
        wakeRampTask?.cancel()
    }

    /// User backed out mid-session.
    func abort() {
        execute(engine.abort(at: Date()))
        tearDown()
    }

    func dismissBatteryAlarm() {
        batteryAlarmActive = false
        wavePlayer.stopBatteryAlarm()
        if phase != .nidra { wavePlayer.fadeOutAndStop(over: 1) }
    }

    /// "I'm already sleepy" — skip straight to monitoring.
    func skipNidra() {
        execute(engine.skipNidra(at: Date()))
    }

    func tearDown() {
        simulationTask?.cancel()
        wakeRampTask?.cancel()
        aggregator?.stop()
        narrator.stop()
        wavePlayer.stop()
        failsafe.cancel()
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
