import AVFoundation
import Foundation
import SoundAnalysis

/// Wraps Apple's built-in sound classifier and surfaces the confidence of its
/// "snoring" label for each analyzed window.
final class SnoreClassifier: NSObject, SNResultsObserving, @unchecked Sendable {
    private var analyzer: SNAudioStreamAnalyzer?
    var onSnoreConfidence: ((Double) -> Void)?

    init(format: AVAudioFormat) {
        super.init()
        let analyzer = SNAudioStreamAnalyzer(format: format)
        guard let request = try? SNClassifySoundRequest(classifierIdentifier: .version1) else {
            return
        }
        request.windowDuration = CMTime(seconds: 3, preferredTimescale: 48_000)
        request.overlapFactor = 0.5
        try? analyzer.add(request, withObserver: self)
        self.analyzer = analyzer
    }

    func analyze(_ buffer: AVAudioPCMBuffer, at when: AVAudioTime) {
        analyzer?.analyze(buffer, atAudioFramePosition: when.sampleTime)
    }

    func request(_ request: SNRequest, didProduce result: SNResult) {
        guard let classification = result as? SNClassificationResult else { return }
        let snore = classification.classification(forIdentifier: "snoring")?.confidence ?? 0
        if snore > 0 {
            onSnoreConfidence?(snore)
        }
    }
}
