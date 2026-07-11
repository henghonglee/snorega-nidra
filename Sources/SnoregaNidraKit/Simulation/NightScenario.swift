import Foundation

/// A segment of a scripted night. Segments compile to synthetic sensor epochs
/// whose feature levels mimic what the live pipeline would report.
public enum ScenarioSegment: Sendable {
    /// Tossing and turning, occasional sounds.
    case restless(minutes: Double)
    /// Lying still but (per the script) not yet asleep — indistinguishable
    /// from sleep to the sensors, which is exactly the point of onset logic.
    case still(minutes: Double)
    /// Asleep at the given stage.
    case sleep(SleepStage, minutes: Double)
    /// Deep-ish sleep with snoring at the given classifier intensity.
    case snoring(minutes: Double, intensity: Double)
    /// A brief nighttime awakening.
    case briefWake(minutes: Double)
    /// From this point on, battery drains linearly to `to`; charging as given.
    /// Consumes no time.
    case batteryDrain(to: Double, charging: Bool)
}

/// A deterministic scripted night: segments plus a seed.
public struct NightScenario: Sendable {
    public var start: Date
    public var segments: [ScenarioSegment]
    public var seed: UInt64

    public init(start: Date, segments: [ScenarioSegment], seed: UInt64 = 0xA0C7) {
        self.start = start
        self.segments = segments
        self.seed = seed
    }

    /// Total scripted duration in seconds.
    public var duration: TimeInterval {
        segments.reduce(0) { total, segment in
            switch segment {
            case let .restless(minutes), let .still(minutes),
                 let .sleep(_, minutes), let .snoring(minutes, _),
                 let .briefWake(minutes):
                return total + minutes * 60
            case .batteryDrain:
                return total
            }
        }
    }

    /// Compile the script into a stream of synthetic sensor epochs.
    public func epochs(config: SleepSessionConfig) -> [SensorEpoch] {
        var rng = SeededRNG(seed: seed)
        var result: [SensorEpoch] = []
        var cursor = start
        var battery = 1.0
        var charging = true
        var drainTarget: Double?
        var drainStartBattery = 1.0
        var drainStartIndex = 0

        // Pre-compute total timed epochs so battery drain can ramp linearly.
        let totalEpochs = max(1, Int(duration / config.epochDuration))

        for segment in segments {
            if case let .batteryDrain(to, isCharging) = segment {
                drainTarget = to
                charging = isCharging
                drainStartBattery = battery
                drainStartIndex = result.count
                continue
            }
            let minutes: Double
            let features: (motion: Double, audio: Double, breathing: Double, snore: Double)
            switch segment {
            case let .restless(m):
                minutes = m
                features = (motion: 0.7, audio: 0.5, breathing: 0.3, snore: 0)
            case let .still(m):
                minutes = m
                features = (motion: 0.05, audio: 0.10, breathing: 0.7, snore: 0)
            case let .sleep(stage, m):
                minutes = m
                switch stage {
                case .light: features = (motion: 0.10, audio: 0.15, breathing: 0.6, snore: 0)
                case .deep: features = (motion: 0.02, audio: 0.08, breathing: 0.9, snore: 0)
                case .awake: features = (motion: 0.7, audio: 0.5, breathing: 0.3, snore: 0)
                }
            case let .snoring(m, intensity):
                minutes = m
                features = (motion: 0.03, audio: 0.55, breathing: 0.7, snore: intensity)
            case let .briefWake(m):
                minutes = m
                features = (motion: 0.8, audio: 0.6, breathing: 0.3, snore: 0)
            case .batteryDrain:
                continue
            }

            let epochCount = max(1, Int(minutes * 60 / config.epochDuration))
            for _ in 0..<epochCount {
                if let target = drainTarget {
                    let remaining = max(1, totalEpochs - drainStartIndex)
                    let progress = min(1, Double(result.count - drainStartIndex + 1) / Double(remaining))
                    battery = drainStartBattery + (target - drainStartBattery) * progress
                }
                result.append(SensorEpoch(
                    timestamp: cursor,
                    duration: config.epochDuration,
                    motionActivity: rng.jittered(features.motion),
                    audioLevel: rng.jittered(features.audio),
                    breathingRegularity: rng.jittered(features.breathing),
                    snoreScore: features.snore > 0 ? rng.jittered(features.snore) : 0,
                    batteryLevel: battery,
                    isCharging: charging
                ))
                cursor = cursor.addingTimeInterval(config.epochDuration)
            }
        }
        return result
    }
}
