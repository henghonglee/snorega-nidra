import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            WaveBackground()
            VStack(spacing: 28) {
                Spacer()
                VStack(spacing: 6) {
                    Text("Snorega Nidra")
                        .font(Theme.titleFont)
                        .foregroundStyle(Theme.moonlight)
                    Text("rest like the tide")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.lavender)
                }

                WakeDialView()
                    .frame(width: 280, height: 280)

                Text("wake around \(model.wakeTimeLabel)")
                    .font(Theme.sectionFont)
                    .foregroundStyle(Theme.mist)
                Text("softly, within ±15 minutes")
                    .font(.footnote)
                    .foregroundStyle(Theme.periwinkle)

                Spacer()

                Button {
                    model.route = .setup
                } label: {
                    Text("Begin the night")
                        .font(Theme.sectionFont)
                        .foregroundStyle(Theme.moonlight)
                        .padding(.vertical, 14)
                        .padding(.horizontal, 44)
                        .background(Capsule().fill(Theme.violet.opacity(0.7)))
                        .overlay(Capsule().stroke(Theme.periwinkle.opacity(0.5), lineWidth: 1))
                }
                .accessibilityIdentifier("beginNight")

                HStack(spacing: 28) {
                    Button {
                        model.route = .snoreAnalytics
                    } label: {
                        Label("snore insights", systemImage: "waveform.path.ecg")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.dawnRose)
                    }
                    .accessibilityIdentifier("snoreInsights")

                    Button {
                        model.route = .history
                    } label: {
                        Label("past nights", systemImage: "moon.stars")
                            .font(Theme.bodyFont)
                            .foregroundStyle(Theme.periwinkle)
                    }
                    .accessibilityIdentifier("pastNights")
                }
                .padding(.bottom, 24)
            }
        }
    }
}
