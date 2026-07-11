import Foundation

/// Turns per-epoch snore classifier scores into merged snoring episodes.
/// An episode needs at least `minEpochs` consecutive scoring epochs; episodes
/// separated by at most `mergeGapEpochs` quiet epochs are merged into one.
public struct SnoreDetector: Sendable {
    private static let threshold = 0.5
    private static let minEpochs = 2
    private static let mergeGapEpochs = 2

    private struct OpenEvent {
        var start: Date
        var end: Date
        var peakScore: Double
        var epochCount: Int
    }

    private var events: [SnoreEvent] = []
    private var open: OpenEvent?
    private var gapRun = 0

    public init() {}

    public mutating func observe(_ epoch: SensorEpoch) {
        if epoch.snoreScore >= Self.threshold {
            gapRun = 0
            if var event = open {
                event.end = epoch.endTimestamp
                event.peakScore = max(event.peakScore, epoch.snoreScore)
                event.epochCount += 1
                open = event
            } else {
                open = OpenEvent(
                    start: epoch.timestamp,
                    end: epoch.endTimestamp,
                    peakScore: epoch.snoreScore,
                    epochCount: 1
                )
            }
        } else if open != nil {
            gapRun += 1
            if gapRun > Self.mergeGapEpochs {
                close()
            }
        }
    }

    /// Close any open episode and return all detected events.
    public mutating func finish() -> [SnoreEvent] {
        close()
        return events
    }

    private mutating func close() {
        if let event = open, event.epochCount >= Self.minEpochs {
            events.append(SnoreEvent(start: event.start, end: event.end, peakScore: event.peakScore))
        }
        open = nil
        gapRun = 0
    }
}
