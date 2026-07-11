import Foundation
import Testing
@testable import SnoregaNidraKit

private let start = Date(timeIntervalSinceReferenceDate: 0)

private func epoch(
    _ index: Int, motion: Double, audio: Double, breathing: Double
) -> SensorEpoch {
    SensorEpoch(
        timestamp: start.addingTimeInterval(Double(index) * 30),
        motionActivity: motion,
        audioLevel: audio,
        breathingRegularity: breathing
    )
}

@Suite struct StageClassifierTests {
    let config = SleepSessionConfig(targetWakeTime: start.addingTimeInterval(8 * 3600))

    private func warmedUpClassifier(
        motion: Double, audio: Double, breathing: Double, epochs: Int = 12
    ) -> (StageClassifier, SleepStage) {
        var classifier = StageClassifier()
        var stage: SleepStage = .awake
        for i in 0..<epochs {
            stage = classifier.classify(
                epoch(i, motion: motion, audio: audio, breathing: breathing),
                config: config
            )
        }
        return (classifier, stage)
    }

    @Test func stillQuietRegularBreathingIsDeep() {
        let (_, stage) = warmedUpClassifier(motion: 0.02, audio: 0.08, breathing: 0.9)
        #expect(stage == .deep)
    }

    @Test func moderateMotionIsLight() {
        let (_, stage) = warmedUpClassifier(motion: 0.10, audio: 0.15, breathing: 0.6)
        #expect(stage == .light)
    }

    @Test func highMotionAndSoundIsAwake() {
        let (_, stage) = warmedUpClassifier(motion: 0.6, audio: 0.5, breathing: 0.3)
        #expect(stage == .awake)
    }

    @Test func singleAnomalousEpochDoesNotFlipStage() {
        var (classifier, stage) = warmedUpClassifier(motion: 0.02, audio: 0.08, breathing: 0.9)
        #expect(stage == .deep)
        // One burst of movement (rolling over) must not register as waking.
        stage = classifier.classify(
            epoch(100, motion: 0.9, audio: 0.6, breathing: 0.2), config: config)
        #expect(stage == .deep)
    }

    @Test func sustainedChangeFlipsStage() {
        var (classifier, stage) = warmedUpClassifier(motion: 0.02, audio: 0.08, breathing: 0.9)
        #expect(stage == .deep)
        for i in 0..<8 {
            stage = classifier.classify(
                epoch(100 + i, motion: 0.9, audio: 0.7, breathing: 0.2), config: config)
        }
        #expect(stage == .awake)
    }
}
