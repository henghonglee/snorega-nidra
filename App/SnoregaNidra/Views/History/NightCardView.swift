import Foundation
import SwiftUI

struct NightCardView: View {
    let summary: NightSummary
    let onDelete: () -> Void

    var body: some View {
        NavigationLink(value: summary.id) {
            VStack(alignment: .leading, spacing: 12) {
                Text(summary.wakeDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(Theme.mist)

                if let report = summary.report {
                    HypnogramChartView(report: report, showsStageLabels: false)
                        .frame(height: 90)
                }

                Rectangle()
                    .fill(Theme.periwinkle.opacity(0.28))
                    .frame(height: 1)

                HStack(spacing: 14) {
                    HistoryScoreRing(score: summary.score, size: 40, lineWidth: 3)
                    HStack(spacing: 16) {
                        metric(NightSummary.durationLabel(summary.asleepDuration), "asleep")
                        metric(NightSummary.percentageLabel(summary.deepFraction), "deep")
                        metric(
                            NightSummary.durationLabel(summary.snoreDuration),
                            "snoring",
                            valueColor: Theme.dawnRose)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Theme.indigo.opacity(0.5)))
            .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
            }
            .tint(Theme.dawnRose)
        }
        .accessibilityIdentifier("nightCard")
    }

    private func metric(_ value: String, _ label: String, valueColor: Color = Theme.moonlight) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.periwinkle)
        }
    }
}

struct HistoryScoreRing: View {
    let score: Int
    let size: CGFloat
    let lineWidth: CGFloat
    var showsLabel = false

    private var progress: Double {
        min(1, max(0, Double(score) / 100))
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.violet.opacity(0.4), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [Theme.periwinkle, Theme.lavender, Theme.mist],
                        center: .center),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 1) {
                Text("\(score)")
                    .font(.system(
                        size: showsLabel ? size * 0.325 : size * 0.36,
                        weight: .ultraLight,
                        design: .serif))
                    .foregroundStyle(Theme.moonlight)
                if showsLabel {
                    Text("sleep score")
                        .font(.caption)
                        .foregroundStyle(Theme.mist)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("sleep score \(score)")
    }
}

struct HistoryMonth: Identifiable {
    let start: Date
    let summaries: [NightSummary]
    let averageScore: Int

    var id: Date { start }

    init(start: Date, summaries: [NightSummary]) {
        self.start = start
        self.summaries = summaries.sorted { $0.wakeDate > $1.wakeDate }
        averageScore = Int(
            (Double(summaries.reduce(0) { $0 + $1.score }) / Double(summaries.count)).rounded())
    }

    static func group(_ summaries: [NightSummary], calendar: Calendar = .current) -> [HistoryMonth] {
        Dictionary(grouping: summaries) { summary in
            calendar.dateInterval(of: .month, for: summary.wakeDate)?.start
                ?? calendar.startOfDay(for: summary.wakeDate)
        }
        .map { HistoryMonth(start: $0.key, summaries: $0.value) }
        .sorted { $0.start > $1.start }
    }
}

struct HistoryMonthSection: View {
    let month: HistoryMonth
    let onDelete: (NightSummary) -> Void

    var body: some View {
        Section {
            ForEach(month.summaries) { summary in
                NightCardView(summary: summary) { onDelete(summary) }
                    .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
                    .historyListRow()
            }
        } header: {
            HStack {
                Text(month.start.formatted(.dateTime.month(.wide)))
                    .font(.system(.body, design: .serif))
                    .foregroundStyle(Theme.moonlight)
                Spacer()
                Text("avg \(month.averageScore)")
                    .font(.system(.caption, design: .serif))
                    .foregroundStyle(Theme.mist)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.violet.opacity(0.7)))
                    .overlay(Capsule().stroke(Theme.lavender.opacity(0.45), lineWidth: 1))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: 12).fill(Theme.midnight.opacity(0.72))
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
        }
        .textCase(nil)
    }
}

extension View {
    func historyListRow() -> some View {
        listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}
