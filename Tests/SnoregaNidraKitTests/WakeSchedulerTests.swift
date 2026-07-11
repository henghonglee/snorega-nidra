import Foundation
import Testing
@testable import SnoregaNidraKit

@Suite struct WakeSchedulerTests {
    // Target wake at reference + 8h; window is [7h45m, 8h15m].
    let target = Date(timeIntervalSinceReferenceDate: 8 * 3600)
    var config: SleepSessionConfig { SleepSessionConfig(targetWakeTime: target) }
    let scheduler = WakeScheduler()

    private func at(_ offsetMinutes: Double) -> Date {
        target.addingTimeInterval(offsetMinutes * 60)
    }

    @Test func beforeWindowNeverFires() {
        #expect(scheduler.decision(stage: .light, at: at(-20), config: config) == nil)
        #expect(scheduler.decision(stage: .awake, at: at(-16), config: config) == nil)
    }

    @Test func deepSleepInsideWindowWaits() {
        #expect(scheduler.decision(stage: .deep, at: at(-10), config: config) == nil)
        #expect(scheduler.decision(stage: .deep, at: at(+10), config: config) == nil)
    }

    @Test func lightSleepInsideWindowFires() {
        #expect(scheduler.decision(stage: .light, at: at(-10), config: config) == .lightSleepInWindow)
        #expect(scheduler.decision(stage: .light, at: at(-15), config: config) == .lightSleepInWindow)
    }

    @Test func awakeInsideWindowFires() {
        #expect(scheduler.decision(stage: .awake, at: at(0), config: config) == .lightSleepInWindow)
    }

    @Test func deadlineFiresRegardlessOfStage() {
        #expect(scheduler.decision(stage: .deep, at: at(+15), config: config) == .windowDeadline)
        #expect(scheduler.decision(stage: .deep, at: at(+20), config: config) == .windowDeadline)
    }
}
