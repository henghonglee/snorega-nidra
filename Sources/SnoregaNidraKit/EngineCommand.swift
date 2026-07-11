import Foundation

/// Side-effect instructions emitted by the engine. The core never performs
/// effects itself; the app (or simulator) executes these.
public enum EngineCommand: Equatable, Sendable {
    /// Start nidra playback (narration + waves, or the user's YouTube pick).
    case beginNidra
    /// Schedule the fail-safe local notification for the given time (wake deadline).
    case scheduleFailsafeAlarm(Date)
    /// Fade nidra audio to silence over the given duration.
    case fadeOutNidra(TimeInterval)
    /// Sleep onset confirmed; sensors keep streaming, UI dims to night mode.
    case beginMonitoring
    /// Start the soft wake ramp (waves fade in, screen glows, haptics later).
    case startWakeSequence(WakeReason)
    /// Battery below threshold and not charging: wake the user to plug in.
    case soundBatteryAlarm
    /// Wake acknowledged in-app; the fail-safe notification is unnecessary.
    case cancelFailsafeAlarm
    /// Session over; persist and export the report.
    case completeSession(SleepSessionReport)
}
