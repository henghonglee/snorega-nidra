import Foundation
import Testing
@testable import SnoregaNidraKit

/// End-to-end simulated nights: the same engine the app ships, driven through
/// entire nights on a virtual clock.
@Suite struct FullNightSimulationTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)

    /// A typical night: 20 min restless, falls asleep, two deep bouts, one
    /// snoring episode, light sleep through the wake window.
    var typicalNight: NightScenario {
        NightScenario(
            start: start,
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
            seed: 42)
    }

    /// Target wake 7 h after lights-out; window [6h45m, 7h15m].
    var config: SleepSessionConfig {
        SleepSessionConfig(targetWakeTime: start.addingTimeInterval(7 * 3600))
    }

    @Test func typicalNightWalksThroughAllPhases() throws {
        let result = NightSimulator.run(scenario: typicalNight, config: config)
        #expect(result.phaseTimeline.map(\.phase) ==
            [.idle, .nidra, .monitoring, .waking, .completed])

        let report = try #require(result.report)

        // Onset: stillness starts at 20 min; 10 min of quiet completes at 30 min.
        let onset = try #require(report.sleepOnset)
        let expectedOnset = start.addingTimeInterval(30 * 60)
        #expect(abs(onset.timeIntervalSince(expectedOnset)) <= 60)

        // Nidra faded exactly once, monitoring began exactly once.
        #expect(result.commandTimes(matching: { $0 == .fadeOutNidra(60) }).count == 1)
        #expect(result.commandTimes(matching: { $0 == .beginMonitoring }).count == 1)

        // Fail-safe alarm scheduled for the deadline at session start, then cancelled.
        #expect(result.commands.first?.command == .beginNidra)
        #expect(result.commands.contains { $0.command == .scheduleFailsafeAlarm(config.wakeDeadline) })
        #expect(result.commands.contains { $0.command == .cancelFailsafeAlarm })

        // Snoring: scripted at [162 min, 177 min]; at least one event overlaps it.
        let snoreStart = start.addingTimeInterval(162 * 60)
        let snoreEnd = start.addingTimeInterval(177 * 60)
        #expect(report.snoreEvents.contains { $0.start < snoreEnd && $0.end > snoreStart })

        // Wake: light sleep well before the window opens, so the soft wake
        // starts right at the window edge (T−15) — never before.
        #expect(report.wakeReason == .lightSleepInWindow)
        #expect(report.wakeTime >= config.wakeWindowStart)
        #expect(report.wakeTime <= config.wakeDeadline)
        let windowLead = report.wakeTime.timeIntervalSince(config.wakeWindowStart)
        #expect(windowLead <= 120, "wake should fire within 2 min of the window opening")

        #expect((0...100).contains(report.score))
        #expect(report.score >= 70, "a decent night should score well, got \(report.score)")
    }

    @Test func deepSleeperIsForcedAwakeExactlyAtDeadline() throws {
        let scenario = NightScenario(
            start: start,
            segments: [.still(minutes: 12), .sleep(.deep, minutes: 430)],
            seed: 9)
        let result = NightSimulator.run(scenario: scenario, config: config)
        let report = try #require(result.report)
        #expect(report.wakeReason == .windowDeadline)
        #expect(report.wakeTime == config.wakeDeadline)
    }

    @Test func drainingBatterySoundsTheChargeAlarmOnce() throws {
        let scenario = NightScenario(
            start: start,
            segments: [
                .still(minutes: 12),
                .sleep(.deep, minutes: 60),
                .batteryDrain(to: 0.05, charging: false),
                .sleep(.deep, minutes: 200),
            ],
            seed: 5)
        let result = NightSimulator.run(scenario: scenario, config: config, autoAcknowledgeWake: false)
        let alarms = result.commandTimes(matching: { $0 == .soundBatteryAlarm })
        #expect(alarms.count == 1)
        // The alarm fires only once the level is actually below 7%.
        let alarmTime = try #require(alarms.first)
        let epochAtAlarm = scenario.epochs(config: config)
            .first { $0.endTimestamp == alarmTime }
        #expect(try #require(epochAtAlarm).batteryLevel < 0.07)
    }

    @Test func goldenHypnogramIsStable() throws {
        let result = NightSimulator.run(scenario: typicalNight, config: config)
        // One char per 10 min from onset: W awake, l light, D deep; second row
        // marks snoring slots. Regenerate by printing `result.asciiHypnogram`
        // if the staging algorithm intentionally changes.
        let expected = """
        WllllDDDDDDDDDllllDDDDDDDDllllllllllll
        .............ss.......................
        """
        #expect(result.asciiHypnogram == expected)
    }
}
