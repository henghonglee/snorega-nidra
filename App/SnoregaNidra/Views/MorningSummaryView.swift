import SnoregaNidraKit
import SwiftData
import SwiftUI

/// The morning after: score, hypnogram, snoring, and quiet confirmations that
/// the night was saved locally and exported to Health.
struct MorningSummaryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var modelContext
    let runner: SessionRunner
    @State private var healthExported: Bool?

    var body: some View {
        ZStack {
            WaveBackground(dawnProgress: 1)
            ScrollView {
                VStack(spacing: 22) {
                    Text("your night")
                        .font(Theme.titleFont)
                        .foregroundStyle(Theme.moonlight)
                        .padding(.top, 30)
                        .accessibilityIdentifier("summaryTitle")

                    if let report = runner.report {
                        ZStack {
                            Circle()
                                .stroke(Theme.violet.opacity(0.4), lineWidth: 10)
                            Circle()
                                .trim(from: 0, to: Double(report.score) / 100)
                                .stroke(
                                    AngularGradient(
                                        colors: [Theme.periwinkle, Theme.lavender, Theme.mist],
                                        center: .center),
                                    style: StrokeStyle(lineWidth: 10, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            VStack {
                                Text("\(report.score)")
                                    .font(.system(size: 52, weight: .ultraLight, design: .serif))
                                    .foregroundStyle(Theme.moonlight)
                                Text("sleep score")
                                    .font(.caption)
                                    .foregroundStyle(Theme.mist)
                            }
                        }
                        .frame(width: 160, height: 160)

                        HypnogramChartView(report: report)
                            .frame(height: 150)
                            .padding(.horizontal, 24)

                        VStack(spacing: 10) {
                            row("moon.zzz.fill",
                                report.sleepOnset.map { "fell asleep \($0.formatted(date: .omitted, time: .shortened))" }
                                    ?? "sleep onset not detected")
                            row("sunrise.fill",
                                "woke \(report.wakeTime.formatted(date: .omitted, time: .shortened)) · \(wakeReasonLabel(report.wakeReason))")
                            row("waveform",
                                report.snoreEvents.isEmpty
                                    ? "no snoring detected"
                                    : "\(report.snoreEvents.count) snoring episode(s) · \(Int(report.totalSnoreDuration / 60)) min")
                            if let exported = healthExported {
                                row(exported ? "heart.fill" : "heart.slash",
                                    exported ? "saved to Apple Health" : "Health export unavailable")
                            }
                        }
                        .padding(.horizontal, 32)
                    }

                    Button {
                        model.endSession()
                    } label: {
                        Text("thank you, tide")
                            .font(Theme.sectionFont)
                            .foregroundStyle(Theme.midnight)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 40)
                            .background(Capsule().fill(Theme.lavender))
                    }
                    .accessibilityIdentifier("closeSummary")
                    .padding(.vertical, 26)
                }
            }
        }
        .task {
            guard let report = runner.report, !runner.reportSaved else { return }
            runner.markReportSaved()
            modelContext.insert(SessionRecord(report: report))
            healthExported = await HealthKitExporter().export(report)
        }
    }

    private func row(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(Theme.periwinkle)
            Text(text).font(Theme.bodyFont).foregroundStyle(Theme.mist)
            Spacer()
        }
    }

    private func wakeReasonLabel(_ reason: WakeReason) -> String {
        switch reason {
        case .lightSleepInWindow: "woken gently in light sleep"
        case .windowDeadline: "woken at the window's edge"
        case .batteryCritical: "battery alarm"
        case .userAbort: "session ended early"
        }
    }
}
