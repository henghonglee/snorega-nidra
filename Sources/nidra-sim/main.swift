import Foundation
import SnoregaNidraKit

// nidra-sim: runs scripted nights through the real SleepSessionEngine on a
// virtual clock and prints what happened — the end-to-end proof that the app
// walks nidra → monitoring → wake correctly, no simulator or device needed.

let lightsOut = Date(timeIntervalSinceReferenceDate: 0)  // displayed as 23:00
let formatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    f.timeZone = TimeZone(identifier: "UTC")
    return f
}()

func clock(_ date: Date) -> String {
    // Reference date renders as 00:00; shift so lights-out reads as 23:00.
    formatter.string(from: date.addingTimeInterval(23 * 3600))
}

func describe(_ command: EngineCommand) -> String {
    switch command {
    case .beginNidra: "begin yoga nidra (narration + waves)"
    case let .scheduleFailsafeAlarm(date): "schedule fail-safe notification for \(clock(date))"
    case let .fadeOutNidra(seconds): "fade nidra to silence over \(Int(seconds)) s"
    case .beginMonitoring: "sleep onset — begin silent monitoring"
    case let .startWakeSequence(reason): "start soft wake ramp (\(reason.rawValue))"
    case .soundBatteryAlarm: "BATTERY ALARM — wake user to plug in"
    case .cancelFailsafeAlarm: "cancel fail-safe notification"
    case .completeSession: "session complete"
    }
}

func isCompleteSession(_ command: EngineCommand) -> Bool {
    if case .completeSession = command { return true }
    return false
}

struct CannedScenario {
    let title: String
    let scenario: NightScenario
    let config: SleepSessionConfig
}

let sevenHours = SleepSessionConfig(targetWakeTime: lightsOut.addingTimeInterval(7 * 3600))

let canned: [CannedScenario] = [
    CannedScenario(
        title: "Typical night — restless start, one snoring bout, light sleep at dawn",
        scenario: NightScenario(
            start: lightsOut,
            segments: [
                .restless(minutes: 20),
                .still(minutes: 12),
                .sleep(.light, minutes: 40),
                .sleep(.deep, minutes: 90),
                .snoring(minutes: 15, intensity: 0.8),
                .sleep(.light, minutes: 30),
                .sleep(.deep, minutes: 80),
                .sleep(.light, minutes: 150),
            ],
            seed: 42),
        config: sevenHours),
    CannedScenario(
        title: "Deep sleeper — never surfaces; forced awake at the T+15 deadline",
        scenario: NightScenario(
            start: lightsOut,
            segments: [.still(minutes: 12), .sleep(.deep, minutes: 430)],
            seed: 9),
        config: sevenHours),
    CannedScenario(
        title: "Charger fell out — battery alarm mid-night",
        scenario: NightScenario(
            start: lightsOut,
            segments: [
                .still(minutes: 12),
                .batteryDrain(to: 0.0, charging: false),
                .sleep(.deep, minutes: 430),
            ],
            seed: 5),
        config: sevenHours),
]

print("snorega-nidra — simulated nights (lights out 23:00, target wake 06:00, window ±15 min)")

for entry in canned {
    print("\n" + String(repeating: "=", count: 72))
    print(entry.title)
    print(String(repeating: "-", count: 72))

    let result = NightSimulator.run(scenario: entry.scenario, config: entry.config)

    print("Phases:")
    for (time, phase) in result.phaseTimeline {
        print("  \(clock(time))  \(phase.rawValue)")
    }

    print("Commands:")
    for (time, command) in result.commands where !isCompleteSession(command) {
        print("  \(clock(time))  \(describe(command))")
    }

    if let report = result.report {
        print("Report:")
        print("  onset: \(report.sleepOnset.map(clock) ?? "never slept")")
        print("  wake:  \(clock(report.wakeTime)) (\(report.wakeReason.rawValue))")
        print("  score: \(report.score)/100")
        let snoreMinutes = Int(report.totalSnoreDuration / 60)
        print("  snoring: \(report.snoreEvents.count) episode(s), \(snoreMinutes) min total")
        print("  hypnogram (10 min/char, W awake / l light / D deep, s = snoring):")
        for line in result.asciiHypnogram.split(separator: "\n") {
            print("    \(line)")
        }
        print("  HealthKit export:")
        for sample in HealthKitMapping.samples(for: report) {
            print("    \(sample.kind.rawValue): \(clock(sample.start)) - \(clock(sample.end))")
        }
    }
}
