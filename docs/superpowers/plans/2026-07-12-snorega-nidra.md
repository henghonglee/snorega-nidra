# Snorega Nidra Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An iOS sleep app that plays Yoga Nidra until sleep onset, monitors sleep (cycles/depth/snoring) from mic + accelerometer, and wakes the user softly inside a ±15 min window — with a virtual-clock simulation testing framework that proves the whole night end-to-end via `swift test` / `swift run nidra-sim`.

**Architecture:** All logic lives in the `SnoregaNidraKit` Swift package as a pull-based engine: the app (or simulator) feeds 30-second `SensorEpoch` summaries into `SleepSessionEngine.ingest(_:)`, which returns `[EngineCommand]` side-effect instructions. No clocks, timers, or sensors inside the core — time comes from epoch timestamps, so a full night runs in milliseconds under test. The SwiftUI app is a thin shell: live sensor adapters (CoreMotion/AVAudioEngine/SoundAnalysis/UIDevice) aggregate real signals into epochs, and command handlers drive audio, haptics, notifications, and HealthKit.

**Tech Stack:** Swift 6 (strict concurrency), Swift Testing (`swift test`), SwiftUI, AVAudioEngine + AVSpeechSynthesizer, SoundAnalysis (built-in snore classifier), CoreMotion, HealthKit, SwiftData, WKWebView (YouTube), XcodeGen for the app project.

## Global Constraints

- iOS deployment target: **17.0**; bundle id `com.henghonglee.snorega-nidra`; product name **Snorega Nidra**.
- Swift tools version 6.1; package must build/test with CLT only (no Xcode): `swift build && swift test` on macOS.
- Core package: **zero UIKit/HealthKit/CoreMotion imports** — protocols only. Foundation allowed.
- Determinism: no `Date()`, `Date.now`, or unseeded randomness in core logic — time flows from epochs; simulator RNG is a seeded LCG.
- Sleep staging is honest 3-stage: `awake / light / deep` (+ snore overlay). No fake REM percentages.
- Wake contract: soft wake starts at first light/awake epoch within `[T−15m, T+15m]`; **guaranteed** forced wake at `T+15m`.
- Onset: 20 consecutive quiet epochs (10 min) during nidra phase → fade nidra over 60 s → monitoring.
- Battery: `< 7%` and not charging during nidra/monitoring → battery alarm command (once).
- UI: watercolor blue/purple, wave-like, calm; night screen near-black; soft wake = 3-min ramp.
- Commit after every green test cycle; conventional commits.

## File Structure

```
Package.swift
Sources/SnoregaNidraKit/
  Models.swift            # SleepPhase, SleepStage, SensorEpoch, SleepSessionConfig,
                          # HypnogramEntry, SnoreEvent, WakeReason, SleepSessionReport
  EngineCommand.swift     # EngineCommand enum
  OnsetDetector.swift     # consecutive-quiet-epoch onset detection
  StageClassifier.swift   # fused depth score + smoothing + hysteresis staging
  SnoreDetector.swift     # epoch snore scores -> merged SnoreEvents
  WakeScheduler.swift     # wake-window decision logic
  BatteryGuard.swift      # <7% unplugged -> alarm (latched)
  SleepScore.swift        # 0-100 score from duration/depth/fragmentation/snore
  HealthKitMapping.swift  # report -> [HealthSample] (pure; no HealthKit import)
  SleepSessionEngine.swift# the state machine composing all of the above
  Simulation/
    SeededRNG.swift       # deterministic LCG RandomNumberGenerator
    NightScenario.swift   # scenario DSL (segments -> synthetic epochs)
    NightSimulator.swift  # run engine over scenario; SimulationResult + ASCII hypnogram
Sources/nidra-sim/main.swift   # CLI: runs canned scenarios, prints phase log + hypnogram
Tests/SnoregaNidraKitTests/
  OnsetDetectorTests.swift, StageClassifierTests.swift, SnoreDetectorTests.swift,
  WakeSchedulerTests.swift, BatteryGuardTests.swift, SleepScoreTests.swift,
  HealthKitMappingTests.swift, EngineFlowTests.swift, GoldenHypnogramTests.swift
App/
  project.yml             # XcodeGen spec (app target + XCUITest smoke target)
  SnoregaNidra/
    SnoregaNidraApp.swift, AppModel.swift
    Theme/WatercolorTheme.swift, Theme/WaveBackground.swift
    Views/HomeView.swift, Views/WakeDialView.swift, Views/SessionSetupView.swift
    Views/SessionView.swift, Views/NidraPlayerView.swift, Views/YouTubeView.swift
    Views/NightMonitorView.swift, Views/WakeView.swift
    Views/MorningSummaryView.swift, Views/HypnogramChartView.swift, Views/HistoryView.swift
    Audio/WavePlayer.swift        # procedural ocean waves (AVAudioEngine source node)
    Audio/NidraNarrator.swift     # yoga nidra script + AVSpeechSynthesizer pacing
    Audio/NidraScript.swift       # the ~25-min script text with timings
    Sensing/LiveEpochAggregator.swift  # mic+motion+battery -> SensorEpoch every 30 s
    Sensing/AudioFeatureTap.swift      # AVAudioEngine tap: RMS, flatness, breathing band
    Sensing/SnoreClassifier.swift      # SoundAnalysis built-in classifier wrapper
    Services/SessionRunner.swift       # owns engine; executes EngineCommands
    Services/NotificationFailsafe.swift, Services/HealthKitExporter.swift
    Storage/SessionStore.swift         # SwiftData record of SleepSessionReport
    Resources/Info.plist (generated via project.yml settings), Assets.xcassets
  SnoregaNidraUITests/SmokeTests.swift
```

## Key Interfaces (contract for all tasks)

```swift
public enum SleepPhase: String, Sendable, Codable { case idle, nidra, monitoring, waking, completed }
public enum SleepStage: String, Sendable, Codable { case awake, light, deep }
public enum WakeReason: String, Sendable, Codable { case lightSleepInWindow, windowDeadline, batteryCritical, userAbort }

public struct SensorEpoch: Sendable, Codable {
    public var timestamp: Date          // epoch start
    public var duration: TimeInterval   // 30
    public var motionActivity: Double   // 0+ activity count (0 = perfectly still)
    public var audioLevel: Double       // 0..1 normalized loudness
    public var breathingRegularity: Double // 0..1 (1 = very regular)
    public var snoreScore: Double       // 0..1 classifier confidence
    public var batteryLevel: Double     // 0..1
    public var isCharging: Bool
}

public struct SleepSessionConfig: Sendable, Codable {
    public var targetWakeTime: Date
    public var wakeWindowRadius: TimeInterval = 15*60
    public var onsetStillnessDuration: TimeInterval = 10*60
    public var epochDuration: TimeInterval = 30
    public var nidraFadeDuration: TimeInterval = 60
    public var batteryAlarmThreshold: Double = 0.07
    public var motionQuietThreshold: Double = 0.15
    public var audioQuietThreshold: Double = 0.35
}

public enum EngineCommand: Equatable, Sendable {
    case beginNidra
    case scheduleFailsafeAlarm(Date)          // T+15m, at session start
    case fadeOutNidra(TimeInterval)
    case beginMonitoring
    case startWakeSequence(WakeReason)
    case soundBatteryAlarm
    case cancelFailsafeAlarm
    case completeSession(SleepSessionReport)
}

public struct SleepSessionReport: Sendable, Codable, Equatable {
    public var startedAt: Date
    public var sleepOnset: Date?
    public var wakeTime: Date
    public var wakeReason: WakeReason
    public var hypnogram: [HypnogramEntry]    // struct { start: Date, stage: SleepStage }
    public var snoreEvents: [SnoreEvent]      // struct { start: Date, end: Date, peakScore: Double }
    public var score: Int                     // 0-100
}

public final class SleepSessionEngine {  // NOT Sendable; single-owner
    public private(set) var phase: SleepPhase
    public init(config: SleepSessionConfig)
    public func start(at: Date) -> [EngineCommand]      // idle -> nidra
    public func skipNidra(at: Date) -> [EngineCommand]  // user taps "already sleepy"
    public func ingest(_ epoch: SensorEpoch) -> [EngineCommand]
    public func acknowledgeWake(at: Date) -> [EngineCommand] // waking -> completed(report)
    public func abort(at: Date) -> [EngineCommand]
}

// Staging internals
struct StageClassifier { mutating func classify(_ epoch: SensorEpoch, config: SleepSessionConfig) -> SleepStage }
// depth score d = 0.55*motionStillness + 0.30*audioQuietness + 0.15*breathingRegularity, EMA-smoothed (alpha 0.3);
// stage: d < 0.45 -> awake, d < 0.75 -> light, else deep; hysteresis: stage changes only after 2 consecutive epochs agreeing.

// Simulation DSL
public enum ScenarioSegment: Sendable {
    case restless(minutes: Double)                 // awake-ish: motion 0.5-1.0, audio 0.4-0.7
    case still(minutes: Double)                    // pre-sleep quiet: motion ~0.05, audio ~0.1
    case sleep(SleepStage, minutes: Double)        // light: motion ~0.10; deep: motion ~0.02, breathing 0.9
    case snoring(minutes: Double, intensity: Double) // deep-ish + snoreScore ~intensity
    case briefWake(minutes: Double)
    case batteryDrain(to: Double, charging: Bool)  // applies from here on
}

public struct NightScenario {
    public var start: Date; public var segments: [ScenarioSegment]; public var seed: UInt64
    public func epochs(config: SleepSessionConfig) -> [SensorEpoch]
}

public struct SimulationResult {
    public var report: SleepSessionReport?
    public var commands: [(Date, EngineCommand)]
    public var phaseTimeline: [(Date, SleepPhase)]
    public var asciiHypnogram: String   // one char per 10 min: W/l/D + s overlay row
}
public struct NightSimulator {
    public static func run(scenario: NightScenario, config: SleepSessionConfig,
                           autoAcknowledgeWake: Bool = true) -> SimulationResult
}
```

---

### Task 1: Package scaffold + Models

**Files:** Create `Package.swift`, `Sources/SnoregaNidraKit/Models.swift`, `Sources/SnoregaNidraKit/EngineCommand.swift`, `Tests/SnoregaNidraKitTests/ModelsTests.swift`

- [ ] Write failing test: `SleepSessionConfig` defaults (window 900 s, onset 600 s, battery 0.07); `SensorEpoch` codable round-trip.
- [ ] `swift test` → fails (no module). Implement models per interfaces above. `swift test` → green. Commit `feat: package scaffold with core models`.

### Task 2: OnsetDetector

**Files:** Create `Sources/SnoregaNidraKit/OnsetDetector.swift`, `Tests/.../OnsetDetectorTests.swift`

**Produces:** `struct OnsetDetector { mutating func observe(_ epoch: SensorEpoch, config: SleepSessionConfig) -> Bool }` — returns true once when 20 consecutive quiet epochs (motion < motionQuietThreshold && audio < audioQuietThreshold) accumulate; any loud/moving epoch resets the counter.

- [ ] Tests: (a) 20 quiet epochs → fires on the 20th; (b) 19 quiet + 1 restless resets — needs 20 more; (c) fires only once. Red → implement counter → green → commit `feat: sleep onset detector`.

### Task 3: StageClassifier

**Files:** Create `StageClassifier.swift`, `Tests/.../StageClassifierTests.swift`

- [ ] Tests: still+quiet+regular epochs → `.deep` after warmup; moderate motion → `.light`; high motion+audio → `.awake`; hysteresis: a single anomalous epoch does NOT flip the stage; two consecutive do. Red → implement per formula in Key Interfaces → green → commit `feat: fused depth staging with hysteresis`.

### Task 4: SnoreDetector

**Files:** Create `SnoreDetector.swift`, `Tests/.../SnoreDetectorTests.swift`

**Produces:** `struct SnoreDetector { mutating func observe(_ epoch: SensorEpoch) -> Void; func finish() -> [SnoreEvent] }` — event = ≥2 consecutive epochs with snoreScore ≥ 0.5; events separated by ≤2 epochs merge; peakScore recorded.

- [ ] Tests: isolated single epoch → no event; 3 consecutive → one event with correct start/end/peak; two bursts with 1-epoch gap merge; with 3-epoch gap stay separate. Red → implement → green → commit `feat: snore episode detection`.

### Task 5: WakeScheduler

**Files:** Create `WakeScheduler.swift`, `Tests/.../WakeSchedulerTests.swift`

**Produces:** `struct WakeScheduler { func decision(stage: SleepStage, at: Date, config: SleepSessionConfig) -> WakeReason? }` — nil before T−15; `.lightSleepInWindow` if stage != .deep within [T−15, T+15); `.windowDeadline` at ≥ T+15 regardless of stage.

- [ ] Tests: deep at T−10 → nil; light at T−10 → fires; deep throughout → fires exactly at T+15 with `.windowDeadline`; light at T−20 → nil. Red → implement → green → commit `feat: wake window scheduler`.

### Task 6: BatteryGuard + SleepScore

**Files:** Create `BatteryGuard.swift`, `SleepScore.swift`, tests for both.

**Produces:** `struct BatteryGuard { mutating func check(_ epoch: SensorEpoch, config: SleepSessionConfig) -> Bool }` (true once, latched; false if charging). `enum SleepScore { static func compute(hypnogram: [HypnogramEntry], snoreEvents: [SnoreEvent], onset: Date?, wake: Date) -> Int }` — base 40 duration factor (7.5h asleep = full), +30 deep fraction (≥25% = full), +20 continuity (≤8 stage transitions/night = full, linear down), −min(10, snoreMinutes/6); clamp 0...100.

- [ ] Tests: 6% not charging → true once; 6% charging → false; 8% → false. Score: scripted 8h night with 30% deep, 4 transitions, no snoring → ≥90; 4h fragmented snore-heavy → ≤50. Red → implement → green → commit `feat: battery guard and sleep score`.

### Task 7: HealthKit mapping

**Files:** Create `HealthKitMapping.swift`, `Tests/.../HealthKitMappingTests.swift`

**Produces:** `public enum HealthSampleKind: String, Codable, Sendable { case inBed, asleepCore, asleepDeep, awake }`, `public struct HealthSample: Equatable, Codable, Sendable { kind, start, end }`, `public enum HealthKitMapping { public static func samples(for report: SleepSessionReport) -> [HealthSample] }` — one `.inBed` spanning start→wake; contiguous hypnogram runs map light→asleepCore, deep→asleepDeep, awake→awake.

- [ ] Tests: report with W/l/l/D/D/l hypnogram → inBed + 4 merged stage samples with exact boundaries. Red → implement run-length merge → green → commit `feat: healthkit sample mapping`.

### Task 8: SleepSessionEngine

**Files:** Create `SleepSessionEngine.swift`, `Tests/.../EngineFlowTests.swift`

Composes Tasks 2–7 per the Key Interfaces contract. `start` → `[.beginNidra, .scheduleFailsafeAlarm(T+15m)]`. During `.nidra`: onset fires → `[.fadeOutNidra(60), .beginMonitoring]`, phase → monitoring; hypnogram records from onset. During `.monitoring`: classify stage, feed snore detector, battery guard (also active in nidra), wake scheduler → `.startWakeSequence(reason)` + phase → waking. `acknowledgeWake` → `[.cancelFailsafeAlarm, .completeSession(report)]`. Battery alarm does NOT change phase (user may plug in and continue); `.abort` → completed with `.userAbort`.

- [ ] Tests: hand-fed epoch sequences — happy path phase order; commands emitted exactly once; report fields (onset time == 20th quiet epoch timestamp; wake reason correct; hypnogram non-empty; score in 0...100). Red → implement → green → commit `feat: sleep session engine state machine`.

### Task 9: Scenario DSL + SeededRNG

**Files:** Create `Simulation/SeededRNG.swift`, `Simulation/NightScenario.swift`, `Tests/.../NightScenarioTests.swift`

SeededRNG: `struct SeededRNG: RandomNumberGenerator { var state: UInt64; mutating func next() -> UInt64 }` (SplitMix64). Scenario segment → epoch feature ranges per the DSL table in Key Interfaces; jitter ±10% via RNG; `batteryDrain` mutates battery fields on all subsequent epochs (linear ramp to target).

- [ ] Tests: same seed → identical epochs; segment durations produce correct epoch counts; deep-sleep epochs are below quiet thresholds; snoring epochs carry snoreScore ≈ intensity. Red → implement → green → commit `feat: night scenario DSL with seeded generator`.

### Task 10: NightSimulator + golden hypnogram + full-flow tests

**Files:** Create `Simulation/NightSimulator.swift`, `Tests/.../GoldenHypnogramTests.swift`, extend `EngineFlowTests.swift`

Simulator: engine.start at scenario.start, ingest every epoch, honor `autoAcknowledgeWake` (call acknowledgeWake on first `.startWakeSequence`), collect commands/phase timeline, render ASCII hypnogram (`W`,`l`,`D` per 10 min + `s`/`.` snore row).

- [ ] Scenario tests: **full night** (restless 20m → still 12m → light 40m → deep 90m → snoring 15m@0.8 → light 30m → deep 80m → light through window) asserts: onset within ±2 epochs of scripted stillness+10m; exactly one fadeOutNidra then beginMonitoring; ≥1 snore event overlapping scripted snoring; wake fires in window with `.lightSleepInWindow`; failsafe scheduled at T+15 then cancelled. **Deep-through-window** scenario → `.windowDeadline` exactly at T+15. **Battery** scenario (drain to 0.05, not charging) → `.soundBatteryAlarm` once. **Golden**: ASCII hypnogram equals checked-in literal. Red → implement → green → commit `feat: virtual-clock night simulator with golden hypnograms`.

### Task 11: nidra-sim CLI

**Files:** Create `Sources/nidra-sim/main.swift`; add executable target to `Package.swift`.

- [ ] `swift run nidra-sim` prints, for 3 canned scenarios (typical / deep-sleeper / low-battery): phase transition log with wall-clock times, command log, ASCII hypnogram, report summary (onset, wake time+reason, score, snore minutes, HealthKit samples). Verify by running it. Commit `feat: nidra-sim end-to-end CLI runner`.

### Task 12: App scaffold (XcodeGen) + theme + wave background

**Files:** Create `App/project.yml`, `App/SnoregaNidra/SnoregaNidraApp.swift`, `AppModel.swift`, `Theme/WatercolorTheme.swift`, `Theme/WaveBackground.swift`

project.yml: iOS 17.0, bundle id, `NSMicrophoneUsageDescription`, `NSHealthShareUsageDescription`, `NSHealthUpdateUsageDescription`, `NSMotionUsageDescription`, `UIBackgroundModes: [audio]`, HealthKit entitlement/capability, local package dependency on SnoregaNidraKit, UITest target. Theme: deep-indigo→violet watercolor palette (`#1B1B3A, #2E2E5C, #5C4D338? no — use indigo/periwinkle/lavender set`), layered animated sine-wave shapes with blur + opacity (TimelineView + Canvas) for the watercolor wash.

- [ ] Commit `feat: app scaffold with watercolor wave theme`.

### Task 13: Home + wake dial + setup flow

**Files:** Create `Views/HomeView.swift`, `Views/WakeDialView.swift`, `Views/SessionSetupView.swift`

Circular wave-styled dial to set wake time; setup flow: wake time → nidra source (In-app / YouTube URL paste with remembered URL / YouTube browser) → placement instructions → Begin.

- [ ] Commit `feat: home, wake dial, session setup flow`.

### Task 14: Nidra audio — script, narrator, wave player

**Files:** Create `Audio/NidraScript.swift` (~25-min body-scan/breath/sankalpa script, array of (line, pause)), `Audio/NidraNarrator.swift` (AVSpeechSynthesizer, rate ~0.42, pitch 0.85, pacing timer, fade support), `Audio/WavePlayer.swift` (AVAudioSourceNode filtered-noise ocean swell, volume ramps).

- [ ] Commit `feat: synthesized yoga nidra narration and procedural waves`.

### Task 15: YouTube embed

**Files:** Create `Views/YouTubeView.swift` — WKWebView, persistent `WKWebsiteDataStore.default()`, URL paste → embed player; "Open YouTube" browser mode for login/playlists.

- [ ] Commit `feat: youtube nidra source with persistent login`.

### Task 16: Live sensing + session runner

**Files:** Create `Sensing/AudioFeatureTap.swift` (mic tap → RMS, spectral flatness via vDSP, 0.1–0.5 Hz breathing-band periodicity), `Sensing/SnoreClassifier.swift` (SNClassifySoundRequest built-in classifier, "snoring" label confidence), `Sensing/LiveEpochAggregator.swift` (30 s aggregation + CMMotionManager activity + UIDevice battery → SensorEpoch), `Services/SessionRunner.swift` (@Observable; owns engine; executes commands: audio fades, wake ramp, notifications, HealthKit, store), `Services/NotificationFailsafe.swift`.

- [ ] Commit `feat: live sensor pipeline and session runner`.

### Task 17: Night flow UI — session, monitor, wake, morning

**Files:** Create `Views/SessionView.swift` (phase-switching container), `Views/NidraPlayerView.swift`, `Views/NightMonitorView.swift` (near-black dimmed sea, tiny phase/battery indicators, idle timer disabled), `Views/WakeView.swift` (3-min dawn gradient ramp, slow-swipe dismiss, haptics at +90 s), `Views/MorningSummaryView.swift` + `Views/HypnogramChartView.swift` (watercolor hypnogram + snore ticks + score), `Views/HistoryView.swift`, `Storage/SessionStore.swift` (SwiftData), `Services/HealthKitExporter.swift` (maps `HealthSample` → `HKCategorySample`).

- [ ] Commit `feat: full night flow UI and morning summary`.

### Task 18: Build verification + UI smoke test

- [ ] If `/Applications/Xcode.app` exists: `xcodegen generate` (install via brew if absent), `xcodebuild -scheme SnoregaNidra -destination 'generic/platform=iOS Simulator' build`, fix until green; add `SnoregaNidraUITests/SmokeTests.swift` (launch → set wake time → begin session → assert nidra UI → deep-link test hook to fast-forward phases via launch argument `-simulatedNight`) and run on a simulator. If Xcode still absent: document exact build steps in README. Commit `feat: app build verification and ui smoke test`.

### Task 19: README + final verification

- [ ] README: concept, architecture diagram, how to run tests/CLI/app, screenshots note, honest-limitations section (staging accuracy, YouTube login caveat). Run full `swift test` + `swift run nidra-sim` one last time; commit `docs: readme and final verification`.

## Self-Review Notes

- Spec coverage: nidra (T14/15), onset (T2), monitoring/staging/snore (T3/T4/T16), wake window (T5), battery alarm (T6), failsafe notifications (T16), HealthKit v1 (T7/T17), watercolor UI (T12–17), testing framework incl. phase-walk end-to-end (T9–11, T18), YouTube login-with-cookies (T15).
- Types cross-checked against Key Interfaces block; engine command names consistent across T8/T10/T16.
