import Foundation

/// Implements the wake-window contract: inside [T−radius, T+radius) the soft
/// wake starts at the first non-deep epoch; at the deadline (T+radius) it
/// starts unconditionally. Never fires before the window.
public struct WakeScheduler: Sendable {
    public init() {}

    public func decision(stage: SleepStage, at time: Date, config: SleepSessionConfig) -> WakeReason? {
        if time >= config.wakeDeadline {
            return .windowDeadline
        }
        guard time >= config.wakeWindowStart else { return nil }
        return stage == .deep ? nil : .lightSleepInWindow
    }
}
