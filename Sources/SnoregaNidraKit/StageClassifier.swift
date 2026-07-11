import Foundation

/// Fuses motion, sound, and breathing regularity into a per-epoch depth score,
/// smooths it with an EMA, and maps it to a stage with hysteresis so a single
/// anomalous epoch (rolling over, a passing car) cannot flip the stage.
public struct StageClassifier: Sendable {
    /// Weight of each signal in the depth score. Motion dominates because
    /// actigraphy is the best-validated phone-sensor sleep signal.
    private static let motionWeight = 0.55
    private static let audioWeight = 0.30
    private static let breathingWeight = 0.15
    /// Motion counts are small when asleep; scale so ~0.33 activity already
    /// zeroes the stillness contribution.
    private static let motionSensitivity = 3.0
    /// EMA smoothing factor for the depth score.
    private static let smoothingAlpha = 0.3
    /// Depth thresholds: below `awakeBelow` = awake, below `lightBelow` = light.
    private static let awakeBelow = 0.45
    private static let lightBelow = 0.75
    /// A new stage must win this many consecutive epochs before it's adopted.
    private static let hysteresisEpochs = 2

    private var smoothedDepth: Double?
    private var currentStage: SleepStage = .awake
    private var candidateStage: SleepStage?
    private var candidateRun = 0

    public init() {}

    /// The smoothed depth score of the most recent epoch, 0...1.
    public private(set) var depthScore: Double = 0

    public mutating func classify(_ epoch: SensorEpoch, config: SleepSessionConfig) -> SleepStage {
        let stillness = max(0, 1 - epoch.motionActivity * Self.motionSensitivity)
        let quietness = 1 - min(1, epoch.audioLevel)
        let raw = Self.motionWeight * stillness
            + Self.audioWeight * quietness
            + Self.breathingWeight * epoch.breathingRegularity

        let smoothed: Double
        if let previous = smoothedDepth {
            smoothed = Self.smoothingAlpha * raw + (1 - Self.smoothingAlpha) * previous
        } else {
            smoothed = raw
        }
        smoothedDepth = smoothed
        depthScore = smoothed

        let instant: SleepStage
        if smoothed < Self.awakeBelow {
            instant = .awake
        } else if smoothed < Self.lightBelow {
            instant = .light
        } else {
            instant = .deep
        }

        if instant == currentStage {
            candidateStage = nil
            candidateRun = 0
        } else if instant == candidateStage {
            candidateRun += 1
            if candidateRun >= Self.hysteresisEpochs {
                currentStage = instant
                candidateStage = nil
                candidateRun = 0
            }
        } else {
            candidateStage = instant
            candidateRun = 1
        }
        return currentStage
    }
}
