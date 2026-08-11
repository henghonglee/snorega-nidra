import SwiftUI

struct HistoryTrendsHeader: View {
    let digest: HistoryDigest

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("last \(digest.nightCount) night\(digest.nightCount == 1 ? "" : "s")")
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(Theme.mist)
                Spacer()
                if let delta = digest.delta {
                    Text(deltaLabel(delta))
                        .font(.caption)
                        .foregroundStyle(delta >= 0 ? Theme.periwinkle : Theme.dawnRose)
                }
            }

            GeometryReader { geometry in
                let barWidth = max(3, (geometry.size.width - CGFloat(13 * 4)) / 14)
                HStack(alignment: .bottom, spacing: 4) {
                    ForEach(Array(digest.sparklineScores.enumerated()), id: \.offset) { index, score in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(barColor(score: score, isNewest: index == digest.sparklineScores.count - 1))
                            .frame(
                                width: barWidth,
                                height: max(6, geometry.size.height * CGFloat(score) / 100))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
            .frame(height: 44)

            Rectangle()
                .fill(Theme.periwinkle.opacity(0.28))
                .frame(height: 1)

            HStack(spacing: 0) {
                stat(value: digest.averageScore.map { String($0) } ?? "—", label: "avg score")
                stat(value: NightSummary.durationLabel(digest.averageAsleepDuration), label: "avg asleep")
                stat(
                    value: NightSummary.durationLabel(digest.averageSnoreDuration),
                    label: "avg snoring",
                    color: Theme.dawnRose)
            }
        }
        .padding(.horizontal, 2)
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("historyTrends")
    }

    private func deltaLabel(_ delta: Int) -> String {
        if delta > 0 { return "▲ \(delta) vs. previous" }
        if delta < 0 { return "▼ \(abs(delta)) vs. previous" }
        return "— even with previous"
    }

    private func barColor(score: Int, isNewest: Bool) -> Color {
        if isNewest { return Theme.mist }
        if score >= 80 { return Theme.lavender }
        if score >= 60 { return Theme.periwinkle }
        return Theme.violet
    }

    private func stat(value: String, label: String, color: Color = Theme.moonlight) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(.title3, design: .serif).weight(.light))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.periwinkle)
        }
        .frame(maxWidth: .infinity)
    }
}
