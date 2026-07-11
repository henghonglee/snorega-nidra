import AVFoundation
import Foundation

/// Speaks the Yoga Nidra script slowly with long pauses, and can fade itself
/// out when the engine reports sleep onset.
@MainActor
final class NidraNarrator: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private var lineIndex = 0
    private var pauseTask: Task<Void, Never>?
    private var fading = false

    /// The line currently being spoken, for on-screen display.
    private(set) var currentText: String = ""
    var onLineChange: ((String) -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func start() {
        lineIndex = 0
        speakNextLine()
    }

    private func speakNextLine() {
        guard !fading, lineIndex < NidraScript.lines.count else { return }
        let line = NidraScript.lines[lineIndex]
        currentText = line.text
        onLineChange?(line.text)

        let utterance = AVSpeechUtterance(string: line.text)
        utterance.rate = 0.42
        utterance.pitchMultiplier = 0.85
        utterance.volume = 0.9
        utterance.preUtteranceDelay = 0
        utterance.postUtteranceDelay = 0
        if let voice = Self.preferredVoice() {
            utterance.voice = voice
        }
        synthesizer.speak(utterance)
    }

    private static func preferredVoice() -> AVSpeechSynthesisVoice? {
        let english = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("en") }
        // Prefer the highest-quality installed English voice.
        return english.max { a, b in
            a.quality.rawValue < b.quality.rawValue
        } ?? AVSpeechSynthesisVoice(language: "en-US")
    }

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in
            guard !self.fading else { return }
            let pause = NidraScript.lines[self.lineIndex].pauseAfter
            self.lineIndex += 1
            self.pauseTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(pause))
                guard !Task.isCancelled else { return }
                self?.speakNextLine()
            }
        }
    }

    /// Stop narrating gracefully: let the current sentence finish, then silence.
    func fadeOut() {
        fading = true
        pauseTask?.cancel()
        // Finish the word being spoken rather than cutting mid-syllable.
        synthesizer.stopSpeaking(at: .word)
        currentText = ""
        onLineChange?("")
    }

    func stop() {
        fading = true
        pauseTask?.cancel()
        synthesizer.stopSpeaking(at: .immediate)
    }
}
