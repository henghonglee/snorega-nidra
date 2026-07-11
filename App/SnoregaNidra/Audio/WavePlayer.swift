import AVFoundation
import Foundation

/// Procedurally generated ocean: pink-ish filtered noise whose loudness swells
/// on a slow ~11-second cycle, like waves arriving on a shore. Also provides
/// the soft-wake ramp and the (deliberately harsher) battery alarm tone.
final class WavePlayer: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?

    // Audio-thread state (only touched inside the render block).
    private final class RenderState: @unchecked Sendable {
        var noiseSeed: UInt64 = 0x5EED
        var brown = 0.0
        var swellPhase = 0.0
        var alarmPhase = 0.0
        /// 0...1 master volume, ramped from the main thread.
        var volume = 0.0
        var targetVolume = 0.0
        /// Volume change per sample toward the target.
        var volumeStep = 0.0002
        var alarmMode = false
    }
    private let state = RenderState()

    func start(volume: Double = 0.6) {
        guard sourceNode == nil else {
            setVolume(volume, over: 2)
            return
        }
        let format = engine.outputNode.outputFormat(forBus: 0)
        let sampleRate = format.sampleRate
        let state = self.state

        let node = AVAudioSourceNode { _, _, frameCount, audioBufferList -> OSStatus in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            for frame in 0..<Int(frameCount) {
                // Ramp master volume toward its target.
                if state.volume < state.targetVolume {
                    state.volume = min(state.targetVolume, state.volume + state.volumeStep)
                } else if state.volume > state.targetVolume {
                    state.volume = max(state.targetVolume, state.volume - state.volumeStep)
                }

                // Cheap xorshift noise.
                state.noiseSeed ^= state.noiseSeed << 13
                state.noiseSeed ^= state.noiseSeed >> 7
                state.noiseSeed ^= state.noiseSeed << 17
                let white = Double(Int64(bitPattern: state.noiseSeed)) / Double(Int64.max)

                // One-pole low-pass turns white noise into a soft rumble.
                state.brown += 0.02 * (white - state.brown)

                // Slow swell: ~11 s per wave, never fully silent.
                state.swellPhase += 2 * .pi / (11.0 * sampleRate)
                let swell = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(state.swellPhase), 2)

                var sample = state.brown * 6.0 * swell

                if state.alarmMode {
                    // Insistent two-tone chirp layered over the waves.
                    state.alarmPhase += 2 * .pi * 660 / sampleRate
                    let pulse = sin(state.swellPhase * 40).sign == .plus ? 1.0 : 0.0
                    sample = sample * 0.3 + 0.5 * pulse * sin(state.alarmPhase)
                }

                let value = Float(sample * state.volume)
                for buffer in buffers {
                    let pointer = buffer.mData!.assumingMemoryBound(to: Float.self)
                    pointer[frame] = value
                }
            }
            return noErr
        }

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        sourceNode = node
        state.targetVolume = volume
        try? engine.start()
    }

    /// Ramp to a new volume over roughly `seconds`.
    func setVolume(_ volume: Double, over seconds: Double) {
        let sampleRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        let delta = abs(volume - state.volume)
        state.volumeStep = max(0.000001, delta / max(1, seconds * sampleRate))
        state.targetVolume = volume
    }

    func fadeOutAndStop(over seconds: Double) {
        setVolume(0, over: seconds)
        DispatchQueue.global().asyncAfter(deadline: .now() + seconds + 0.5) { [weak self] in
            self?.stop()
        }
    }

    func startBatteryAlarm() {
        start(volume: max(0.8, state.targetVolume))
        state.alarmMode = true
        setVolume(0.9, over: 3)
    }

    func stopBatteryAlarm() {
        state.alarmMode = false
    }

    func stop() {
        guard sourceNode != nil else { return }
        engine.stop()
        if let node = sourceNode {
            engine.detach(node)
        }
        sourceNode = nil
        state.volume = 0
        state.targetVolume = 0
        state.alarmMode = false
    }
}
