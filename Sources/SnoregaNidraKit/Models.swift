import Foundation

/// The phase of an overnight session, from lights-out to morning.
public enum SleepPhase: String, Sendable, Codable {
    case idle, nidra, monitoring, waking, completed
}

/// Honest 3-stage sleep staging. Phone sensors cannot credibly resolve REM,
/// so we do not claim it.
public enum SleepStage: String, Sendable, Codable {
    case awake, light, deep
}

/// Why the wake sequence (or session end) was triggered.
public enum WakeReason: String, Sendable, Codable {
    case lightSleepInWindow
    case windowDeadline
    case batteryCritical
    case userAbort
}

/// A 30-second summary of everything the sensors observed.
/// This is the only input the core engine ever sees; live sensing and the
/// simulator both speak this type.
public struct SensorEpoch: Sendable, Codable, Equatable {
    /// Epoch start time.
    public var timestamp: Date
    public var duration: TimeInterval
    /// Accelerometer activity count; 0 = perfectly still, ~1 = tossing/turning.
    public var motionActivity: Double
    /// Normalized loudness 0...1.
    public var audioLevel: Double
    /// Periodicity of sound energy in the breathing band, 0...1 (1 = very regular).
    public var breathingRegularity: Double
    /// Snore classifier confidence 0...1 for this epoch.
    public var snoreScore: Double
    /// Battery level 0...1.
    public var batteryLevel: Double
    public var isCharging: Bool

    public init(
        timestamp: Date,
        duration: TimeInterval = 30,
        motionActivity: Double,
        audioLevel: Double,
        breathingRegularity: Double,
        snoreScore: Double = 0,
        batteryLevel: Double = 1,
        isCharging: Bool = true
    ) {
        self.timestamp = timestamp
        self.duration = duration
        self.motionActivity = motionActivity
        self.audioLevel = audioLevel
        self.breathingRegularity = breathingRegularity
        self.snoreScore = snoreScore
        self.batteryLevel = batteryLevel
        self.isCharging = isCharging
    }

    /// End of the epoch interval.
    public var endTimestamp: Date { timestamp.addingTimeInterval(duration) }
}

/// Tunable parameters for a session. Defaults implement the agreed contract:
/// ±15 min wake window, 10 min stillness onset, 60 s nidra fade, 7% battery alarm.
public struct SleepSessionConfig: Sendable, Codable {
    public var targetWakeTime: Date
    public var wakeWindowRadius: TimeInterval
    public var onsetStillnessDuration: TimeInterval
    public var epochDuration: TimeInterval
    public var nidraFadeDuration: TimeInterval
    public var batteryAlarmThreshold: Double
    public var motionQuietThreshold: Double
    public var audioQuietThreshold: Double

    public init(
        targetWakeTime: Date,
        wakeWindowRadius: TimeInterval = 15 * 60,
        onsetStillnessDuration: TimeInterval = 10 * 60,
        epochDuration: TimeInterval = 30,
        nidraFadeDuration: TimeInterval = 60,
        batteryAlarmThreshold: Double = 0.07,
        motionQuietThreshold: Double = 0.15,
        audioQuietThreshold: Double = 0.35
    ) {
        self.targetWakeTime = targetWakeTime
        self.wakeWindowRadius = wakeWindowRadius
        self.onsetStillnessDuration = onsetStillnessDuration
        self.epochDuration = epochDuration
        self.nidraFadeDuration = nidraFadeDuration
        self.batteryAlarmThreshold = batteryAlarmThreshold
        self.motionQuietThreshold = motionQuietThreshold
        self.audioQuietThreshold = audioQuietThreshold
    }

    /// Earliest moment the soft wake may start (T − radius).
    public var wakeWindowStart: Date { targetWakeTime.addingTimeInterval(-wakeWindowRadius) }
    /// Hard deadline: the alarm always fires by this moment (T + radius).
    public var wakeDeadline: Date { targetWakeTime.addingTimeInterval(wakeWindowRadius) }
    /// Number of consecutive quiet epochs that constitutes sleep onset.
    public var onsetEpochCount: Int { max(1, Int(onsetStillnessDuration / epochDuration)) }
}

/// One contiguous run of a sleep stage in the night's hypnogram.
public struct HypnogramEntry: Sendable, Codable, Equatable {
    public var start: Date
    public var stage: SleepStage

    public init(start: Date, stage: SleepStage) {
        self.start = start
        self.stage = stage
    }
}

/// A detected snoring episode.
public struct SnoreEvent: Sendable, Codable, Equatable {
    public var start: Date
    public var end: Date
    public var peakScore: Double

    public init(start: Date, end: Date, peakScore: Double) {
        self.start = start
        self.end = end
        self.peakScore = peakScore
    }

    public var duration: TimeInterval { end.timeIntervalSince(start) }
}

/// Morning summary of a completed session.
public struct SleepSessionReport: Sendable, Codable, Equatable {
    public var startedAt: Date
    public var sleepOnset: Date?
    public var wakeTime: Date
    public var wakeReason: WakeReason
    public var hypnogram: [HypnogramEntry]
    public var snoreEvents: [SnoreEvent]
    /// 0...100 composite of duration, depth, and continuity, minus snore penalty.
    public var score: Int

    public init(
        startedAt: Date,
        sleepOnset: Date?,
        wakeTime: Date,
        wakeReason: WakeReason,
        hypnogram: [HypnogramEntry],
        snoreEvents: [SnoreEvent],
        score: Int
    ) {
        self.startedAt = startedAt
        self.sleepOnset = sleepOnset
        self.wakeTime = wakeTime
        self.wakeReason = wakeReason
        self.hypnogram = hypnogram
        self.snoreEvents = snoreEvents
        self.score = score
    }

    public var totalSnoreDuration: TimeInterval {
        snoreEvents.reduce(0) { $0 + $1.duration }
    }
}
