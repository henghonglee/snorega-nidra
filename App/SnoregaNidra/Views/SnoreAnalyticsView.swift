import SnoregaNidraKit
import SwiftData
import SwiftUI

struct SnoreAnalyticsView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \SessionRecord.wakeTime, order: .reverse) private var records: [SessionRecord]

    private var digest: SnoreAnalyticsDigest {
        SnoreAnalyticsDigest(reports: records.compactMap(\.report))
    }

    var body: some View {
        ZStack {
            WaveBackground()
            VStack(spacing: 0) {
                header
                if digest.nights.isEmpty {
                    emptyState
                } else {
                    dashboard
                }
            }
        }
        .accessibilityIdentifier("snoreAnalytics")
    }

    private var header: some View {
        HStack {
            Button {
                model.route = .home
            } label: {
                Image(systemName: "chevron.left")
                    .foregroundStyle(Theme.periwinkle)
                    .frame(width: 24, height: 32)
            }
            .accessibilityIdentifier("snoreAnalyticsBack")
            Spacer()
            VStack(spacing: 1) {
                Text("snore insights")
                    .font(Theme.sectionFont)
                    .foregroundStyle(Theme.moonlight)
                    .accessibilityIdentifier("snoreAnalyticsTitle")
                Text("last \(digest.nights.count) night\(digest.nights.count == 1 ? "" : "s")")
                    .font(.caption2)
                    .foregroundStyle(Theme.periwinkle)
            }
            Spacer()
            Color.clear.frame(width: 24, height: 32)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(Theme.dawnRose)
            Text("your night has a rhythm")
                .font(Theme.sectionFont)
                .foregroundStyle(Theme.moonlight)
            Text("After your first recorded night, this page will show how often you snore, how long it lasts, and when it tends to surface.")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.periwinkle)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 38)
            Spacer()
        }
    }

    private var dashboard: some View {
        ScrollView {
            VStack(spacing: 18) {
                overviewCard
                statGrid
                nightlyTrend
                timingCard
                recentNights
                privacyNote
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
    }

    private var overviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(NightSummary.durationLabel(digest.averageSnoreDuration))
                        .font(.system(size: 38, weight: .ultraLight, design: .serif))
                        .foregroundStyle(Theme.dawnRose)
                    Text("average snoring per night")
                        .font(.caption)
                        .foregroundStyle(Theme.periwinkle)
                }
                Spacer()
                trendBadge
            }

            Rectangle()
                .fill(Theme.periwinkle.opacity(0.22))
                .frame(height: 1)

            Text(overviewSentence)
                .font(.system(.subheadline, design: .serif))
                .foregroundStyle(Theme.mist)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .background(cardBackground)
        .accessibilityIdentifier("snoreOverview")
    }

    @ViewBuilder
    private var trendBadge: some View {
        if let delta = digest.recentBurdenDelta {
            let improving = delta <= 0
            VStack(spacing: 2) {
                Image(systemName: improving ? "arrow.down.right" : "arrow.up.right")
                Text("\(percentagePoints(abs(delta))) pts")
                    .font(.caption2)
                Text("vs prior 7")
                    .font(.caption2)
                    .opacity(0.8)
            }
            .foregroundStyle(improving ? Theme.lavender : Theme.dawnRose)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Capsule().fill(Theme.midnight.opacity(0.55)))
        }
    }

    private var overviewSentence: String {
        let count = digest.snoreFreeNightCount
        if count == digest.nights.count {
            return "No snoring was detected in this window."
        }
        if count > 0 {
            return "\(count) of \(digest.nights.count) nights were snore-free. Your longest detected episode was \(NightSummary.durationLabel(digest.longestEpisodeDuration))."
        }
        return "Snoring appeared each night in this window. Your longest detected episode was \(NightSummary.durationLabel(digest.longestEpisodeDuration))."
    }

    private var statGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            statCard(
                value: decimal(digest.averageEpisodeCount),
                label: "episodes / night",
                icon: "waveform")
            statCard(
                value: digest.episodesPerAsleepHour.map(decimal) ?? "—",
                label: "episodes / asleep hr",
                icon: "clock")
            statCard(
                value: "\(digest.snoreFreeNightCount)",
                label: "snore-free nights",
                icon: "moon.zzz")
            statCard(
                value: NightSummary.durationLabel(digest.longestEpisodeDuration),
                label: "longest episode",
                icon: "timer")
        }
    }

    private func statCard(value: String, label: String, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(Theme.dawnRose)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.system(.title3, design: .serif).weight(.light))
                    .foregroundStyle(Theme.moonlight)
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(Theme.periwinkle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(cardBackground)
    }

    private var nightlyTrend: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("nightly snore share", detail: "% of estimated sleep")

            GeometryReader { geometry in
                let oldestFirst = Array(digest.nights.reversed())
                let spacing: CGFloat = 7
                let width = max(5, (geometry.size.width - spacing * CGFloat(max(0, oldestFirst.count - 1))) / CGFloat(max(1, oldestFirst.count)))
                HStack(alignment: .bottom, spacing: spacing) {
                    ForEach(Array(oldestFirst.enumerated()), id: \.offset) { index, night in
                        VStack(spacing: 5) {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 4)
                                .fill(index == oldestFirst.count - 1 ? Theme.dawnRose : Theme.lavender.opacity(0.78))
                                .frame(
                                    width: width,
                                    height: trendBarHeight(night.snoreFraction, available: geometry.size.height - 22))
                            Text(night.wakeTime.formatted(.dateTime.weekday(.narrow)))
                                .font(.system(size: 9, design: .rounded))
                                .foregroundStyle(Theme.periwinkle)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(trendAccessibilityLabel(night))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
            .frame(height: 112)
        }
        .padding(18)
        .background(cardBackground)
        .accessibilityIdentifier("snoreNightlyTrend")
    }

    private var timingCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeading("when it surfaced", detail: "across the sleep window")

            if digest.totalPeriodDuration > 0 {
                ForEach(SnorePeriod.allCases, id: \.self) { period in
                    timingRow(period)
                }
                if let period = digest.mostActivePeriod {
                    Text("Most of your detected snoring was in the \(period.rawValue) part of the night.")
                        .font(.caption)
                        .foregroundStyle(Theme.mist)
                        .padding(.top, 2)
                }
            } else {
                Text("No snoring events to place on the night yet.")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.periwinkle)
            }
        }
        .padding(18)
        .background(cardBackground)
        .accessibilityIdentifier("snoreTiming")
    }

    private func timingRow(_ period: SnorePeriod) -> some View {
        let duration = digest.duration(in: period)
        let fraction = duration / digest.totalPeriodDuration
        return HStack(spacing: 10) {
            Text(period.rawValue)
                .font(.caption)
                .foregroundStyle(Theme.periwinkle)
                .frame(width: 44, alignment: .leading)
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.midnight.opacity(0.65))
                    Capsule()
                        .fill(periodColor(period))
                        .frame(width: max(4, geometry.size.width * CGFloat(fraction)))
                }
            }
            .frame(height: 9)
            Text("\(Int((fraction * 100).rounded()))%")
                .font(.caption2)
                .foregroundStyle(Theme.mist)
                .frame(width: 30, alignment: .trailing)
        }
    }

    private var recentNights: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeading("recent nights", detail: "newest first")
            ForEach(Array(digest.nights.prefix(7).enumerated()), id: \.offset) { _, night in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(night.wakeTime.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                            .font(.system(.subheadline, design: .serif))
                            .foregroundStyle(Theme.mist)
                        Text("\(night.episodeCount) episode\(night.episodeCount == 1 ? "" : "s")")
                            .font(.caption2)
                            .foregroundStyle(Theme.periwinkle)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(NightSummary.durationLabel(night.snoreDuration))
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundStyle(night.episodeCount == 0 ? Theme.lavender : Theme.dawnRose)
                        Text(night.snoreFraction.map { "\(percentagePoints($0))% of sleep" } ?? "sleep share —")
                            .font(.caption2)
                            .foregroundStyle(Theme.periwinkle)
                    }
                }
                .padding(.vertical, 4)

                if night.wakeTime != digest.nights.prefix(7).last?.wakeTime {
                    Rectangle()
                        .fill(Theme.periwinkle.opacity(0.16))
                        .frame(height: 1)
                }
            }
        }
        .padding(18)
        .background(cardBackground)
        .accessibilityIdentifier("snoreRecentNights")
    }

    private var privacyNote: some View {
        Label("On-device estimates only. Audio is analyzed live and never recorded or uploaded.", systemImage: "lock.shield")
            .font(.caption2)
            .foregroundStyle(Theme.periwinkle)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 8)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 20)
            .fill(Theme.indigo.opacity(0.58))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Theme.periwinkle.opacity(0.14), lineWidth: 1))
    }

    private func sectionHeading(_ title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(.subheadline, design: .serif))
                .foregroundStyle(Theme.mist)
            Spacer()
            Text(detail)
                .font(.caption2)
                .foregroundStyle(Theme.periwinkle)
        }
    }

    private func trendBarHeight(_ fraction: Double?, available: CGFloat) -> CGFloat {
        guard let fraction else { return 4 }
        // Twelve percent fills the chart; larger values remain visibly capped.
        return max(4, available * CGFloat(min(1, fraction / 0.12)))
    }

    private func trendAccessibilityLabel(_ night: SnoreNightInsight) -> String {
        let date = night.wakeTime.formatted(date: .abbreviated, time: .omitted)
        guard let fraction = night.snoreFraction else { return "\(date), sleep share unavailable" }
        return "\(date), \(percentagePoints(fraction)) percent of sleep spent snoring"
    }

    private func periodColor(_ period: SnorePeriod) -> Color {
        switch period {
        case .early: Theme.periwinkle
        case .middle: Theme.lavender
        case .late: Theme.dawnRose
        }
    }

    private func percentagePoints(_ value: Double) -> String {
        String(format: "%.1f", value * 100)
    }

    private func decimal(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}
