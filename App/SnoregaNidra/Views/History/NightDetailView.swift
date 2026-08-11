import Foundation
import SnoregaNidraKit
import SwiftUI

struct NightDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let summary: NightSummary
    let onRequestDelete: (NightSummary) -> Void

    var body: some View {
        ZStack {
            WaveBackground()
            ScrollView {
                VStack(spacing: 22) {
                    header

                    HistoryScoreRing(score: summary.score, size: 160, lineWidth: 10, showsLabel: true)

                    if let report = summary.report {
                        HypnogramChartView(
                            report: report,
                            showsStageLabels: true,
                            showsStageGuides: true)
                            .frame(height: 150)
                            .padding(.horizontal, 24)

                        stageMix
                            .padding(.horizontal, 24)

                        detailRows(report)
                            .padding(.horizontal, 24)
                    } else {
                        Text("The details for this night couldn’t be read, but its date and score are still here.")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.periwinkle)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 38)
                    }

                    Button {
                        onRequestDelete(summary)
                    } label: {
                        Label("delete this night", systemImage: "trash")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.dawnRose)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 28)
                            .background(Capsule().fill(Theme.indigo.opacity(0.7)))
                            .overlay(Capsule().stroke(Theme.dawnRose.opacity(0.75), lineWidth: 1))
                    }
                    .accessibilityIdentifier("deleteNight")
                    .padding(.vertical, 12)
                }
                .padding(.bottom, 28)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityIdentifier("nightDetail")
    }

    private var header: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .foregroundStyle(Theme.periwinkle)
                    .frame(width: 24, height: 32)
            }
            .accessibilityIdentifier("nightDetailBack")
            Spacer()
            Text(summary.wakeDate.formatted(.dateTime.weekday(.wide).month(.wide).day().year()))
                .font(Theme.sectionFont)
                .foregroundStyle(Theme.moonlight)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Spacer()
            Color.clear.frame(width: 24, height: 32)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }

    @ViewBuilder
    private var stageMix: some View {
        let deep = summary.deepDuration ?? 0
        let light = summary.lightDuration ?? 0
        let awake = summary.awakeDuration ?? 0
        let total = deep + light + awake

        VStack(alignment: .leading, spacing: 12) {
            Text("sleep stage mix")
                .font(.system(.subheadline, design: .serif))
                .foregroundStyle(Theme.mist)

            if total > 0 {
                GeometryReader { geometry in
                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(Theme.violet)
                            .frame(width: geometry.size.width * CGFloat(deep / total))
                        Rectangle()
                            .fill(Theme.periwinkle)
                            .frame(width: geometry.size.width * CGFloat(light / total))
                        Rectangle()
                            .fill(Theme.mist)
                            .frame(width: geometry.size.width * CGFloat(awake / total))
                    }
                    .clipShape(Capsule())
                }
                .frame(height: 12)
            }

            HStack(spacing: 14) {
                stageLegend("deep", duration: summary.deepDuration, color: Theme.violet)
                stageLegend("light", duration: summary.lightDuration, color: Theme.periwinkle)
                stageLegend("awake", duration: summary.awakeDuration, color: Theme.mist)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.indigo.opacity(0.5)))
    }

    private func stageLegend(_ name: String, duration: TimeInterval?, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.caption2).foregroundStyle(Theme.periwinkle)
                Text(NightSummary.durationLabel(duration))
                    .font(.caption)
                    .foregroundStyle(Theme.moonlight)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func detailRows(_ report: SleepSessionReport) -> some View {
        VStack(spacing: 0) {
            detailRow(
                icon: "moon.fill",
                label: "lights out",
                value: report.startedAt.formatted(date: .omitted, time: .shortened))
            divider
            detailRow(
                icon: "moon.zzz.fill",
                label: "sleep onset",
                value: summary.onset?.formatted(date: .omitted, time: .shortened) ?? "not detected")
            divider
            detailRow(
                icon: "sunrise.fill",
                label: "wake time",
                value: "\(summary.wakeDate.formatted(date: .omitted, time: .shortened)) · \(summary.wakeReasonLabel ?? "reason unavailable")")
            divider
            detailRow(
                icon: "waveform",
                label: "snoring",
                value: snoreLabel)
            divider
            detailRow(
                icon: "arrow.triangle.2.circlepath",
                label: "stage changes",
                value: summary.transitionCount.map { String($0) } ?? "—")
            divider
            detailRow(
                icon: "heart.fill",
                label: "Apple Health",
                value: "kept in Apple Health")
        }
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.indigo.opacity(0.5)))
    }

    private var snoreLabel: String {
        guard let count = summary.snoreEpisodeCount else { return "—" }
        let noun = count == 1 ? "episode" : "episodes"
        return "\(count) \(noun) · \(NightSummary.durationLabel(summary.snoreDuration))"
    }

    private func detailRow(icon: String, label: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(label == "Apple Health" ? Theme.dawnRose : Theme.periwinkle)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(Theme.periwinkle)
                Text(value)
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.mist)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.periwinkle.opacity(0.2))
            .frame(height: 1)
            .padding(.leading, 50)
    }
}
