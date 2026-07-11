import Foundation

/// Detects sleep onset during the nidra phase: the user is considered asleep
/// after `config.onsetEpochCount` consecutive quiet epochs (still AND silent).
/// Any restless or loud epoch resets the run.
public struct OnsetDetector: Sendable {
    private var quietRun = 0
    private var hasFired = false

    public init() {}

    /// Feed one epoch; returns true exactly once, on the epoch that completes
    /// the required quiet run.
    public mutating func observe(_ epoch: SensorEpoch, config: SleepSessionConfig) -> Bool {
        guard !hasFired else { return false }
        let quiet = epoch.motionActivity < config.motionQuietThreshold
            && epoch.audioLevel < config.audioQuietThreshold
        quietRun = quiet ? quietRun + 1 : 0
        if quietRun >= config.onsetEpochCount {
            hasFired = true
            return true
        }
        return false
    }
}
