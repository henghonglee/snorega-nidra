import CoreMotion
import Foundation
import SnoregaNidraKit
import UIKit

/// Fuses microphone features, accelerometer activity, and battery state into
/// one `SensorEpoch` every `epochDuration` seconds.
@MainActor
final class LiveEpochAggregator {
    private let audioTap = AudioFeatureTap()
    private let motionManager = CMMotionManager()
    private let motionAccumulator = MotionAccumulator()
    private var timer: Timer?

    var onEpoch: ((SensorEpoch) -> Void)?

    func start(epochDuration: TimeInterval) {
        UIDevice.current.isBatteryMonitoringEnabled = true
        audioTap.start()

        if motionManager.isAccelerometerAvailable {
            motionManager.accelerometerUpdateInterval = 0.1
            let accumulator = motionAccumulator
            motionManager.startAccelerometerUpdates(to: .main) { data, _ in
                guard let data else { return }
                accumulator.add(data.acceleration)
            }
        }

        timer = Timer.scheduledTimer(withTimeInterval: epochDuration, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.emitEpoch(duration: epochDuration)
            }
        }
    }

    private func emitEpoch(duration: TimeInterval) {
        let audio = audioTap.drainEpochFeatures()
        let motion = motionAccumulator.drain()
        let device = UIDevice.current
        let level = device.batteryLevel < 0 ? 1.0 : Double(device.batteryLevel)
        let charging = device.batteryState == .charging || device.batteryState == .full

        let epoch = SensorEpoch(
            timestamp: Date().addingTimeInterval(-duration),
            duration: duration,
            motionActivity: motion,
            audioLevel: audio.audioLevel,
            breathingRegularity: audio.breathingRegularity,
            snoreScore: audio.snoreScore,
            batteryLevel: level,
            isCharging: charging
        )
        onEpoch?(epoch)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        audioTap.stop()
        motionManager.stopAccelerometerUpdates()
    }
}

/// Accumulates accelerometer jerk into a 0-ish...1-ish activity count matching
/// what the scenario DSL scripts: ~0.02 in deep sleep, ~0.7 tossing about.
final class MotionAccumulator: @unchecked Sendable {
    private let lock = NSLock()
    private var previous: CMAcceleration?
    private var totalJerk = 0.0
    private var sampleCount = 0

    func add(_ acceleration: CMAcceleration) {
        lock.lock()
        defer { lock.unlock() }
        if let p = previous {
            let jerk = abs(acceleration.x - p.x)
                + abs(acceleration.y - p.y)
                + abs(acceleration.z - p.z)
            totalJerk += jerk
            sampleCount += 1
        }
        previous = acceleration
    }

    /// Mean per-sample jerk scaled into the engine's activity range.
    func drain() -> Double {
        lock.lock()
        defer {
            totalJerk = 0
            sampleCount = 0
            lock.unlock()
        }
        guard sampleCount > 0 else { return 0 }
        let mean = totalJerk / Double(sampleCount)
        return min(1, mean * 12)
    }
}
