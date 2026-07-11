import Foundation

/// Fires (once) when battery drops below the alarm threshold while unplugged,
/// so the user is woken to plug the phone in rather than losing monitoring
/// and — worse — the morning alarm.
public struct BatteryGuard: Sendable {
    private var hasFired = false

    public init() {}

    public mutating func check(_ epoch: SensorEpoch, config: SleepSessionConfig) -> Bool {
        guard !hasFired,
              !epoch.isCharging,
              epoch.batteryLevel < config.batteryAlarmThreshold
        else { return false }
        hasFired = true
        return true
    }
}
