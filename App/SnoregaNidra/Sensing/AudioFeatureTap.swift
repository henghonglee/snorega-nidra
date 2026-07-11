import AVFoundation
import Foundation

/// Taps the microphone and reduces it to the two acoustic features the engine
/// needs: normalized loudness and breathing-band regularity. Raw audio is
/// analyzed in memory and discarded — nothing is recorded or stored.
final class AudioFeatureTap: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let lock = NSLock()

    // Envelope of RMS values sampled ~10x/second, cleared every epoch.
    private var envelope: [Double] = []
    private var snorePeak: Double = 0
    private var classifier: SnoreClassifier?
    private var running = false

    func start() {
        guard !running else { return }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else { return }

        let classifier = SnoreClassifier(format: format)
        self.classifier = classifier

        // ~0.1 s buffers -> ~10 envelope samples per second.
        let bufferSize = AVAudioFrameCount(format.sampleRate / 10)
        input.installTap(onBus: 0, bufferSize: bufferSize, format: format) { [weak self] buffer, when in
            guard let self, let channel = buffer.floatChannelData?[0] else { return }
            let frames = Int(buffer.frameLength)
            guard frames > 0 else { return }
            var sum = 0.0
            for i in 0..<frames {
                let sample = Double(channel[i])
                sum += sample * sample
            }
            let rms = (sum / Double(frames)).squareRoot()

            self.lock.lock()
            self.envelope.append(rms)
            self.lock.unlock()

            self.classifier?.analyze(buffer, at: when)
        }

        classifier.onSnoreConfidence = { [weak self] confidence in
            guard let self else { return }
            lock.lock()
            snorePeak = max(snorePeak, confidence)
            lock.unlock()
        }

        engine.prepare()
        try? engine.start()
        running = engine.isRunning
    }

    func stop() {
        guard running else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        running = false
    }

    /// Collapse everything heard since the last call into epoch features.
    /// Returns (audioLevel 0...1, breathingRegularity 0...1, snoreScore 0...1).
    func drainEpochFeatures() -> (audioLevel: Double, breathingRegularity: Double, snoreScore: Double) {
        lock.lock()
        let samples = envelope
        let snore = snorePeak
        envelope.removeAll(keepingCapacity: true)
        snorePeak = 0
        lock.unlock()

        guard samples.count > 20 else { return (0.05, 0.5, snore) }

        // Loudness: mean RMS mapped from [-55 dBFS, -15 dBFS] to 0...1.
        let mean = samples.reduce(0, +) / Double(samples.count)
        let db = 20 * log10(max(mean, 1e-9))
        let level = min(1, max(0, (db + 55) / 40))

        return (level, Self.breathingRegularity(of: samples), snore)
    }

    /// Autocorrelation of the loudness envelope: regular breathing (a period
    /// of roughly 2–8 s) produces a strong peak in that lag range.
    static func breathingRegularity(of envelope: [Double]) -> Double {
        let n = envelope.count
        let mean = envelope.reduce(0, +) / Double(n)
        let centered = envelope.map { $0 - mean }
        let energy = centered.reduce(0) { $0 + $1 * $1 }
        guard energy > 1e-12 else { return 0.5 }

        // ~10 samples/second: lags 20...80 = periods of 2...8 s.
        var best = 0.0
        var lag = 20
        while lag <= min(80, n - 1) {
            var sum = 0.0
            for i in 0..<(n - lag) {
                sum += centered[i] * centered[i + lag]
            }
            best = max(best, sum / energy)
            lag += 2
        }
        return min(1, max(0, best))
    }
}
