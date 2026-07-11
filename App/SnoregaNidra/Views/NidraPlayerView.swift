import SwiftUI

/// The falling-asleep phase: waves and narration (or the YouTube pick), with
/// the current script line floating over the sea.
struct NidraPlayerView: View {
    @Environment(AppModel.self) private var model
    let runner: SessionRunner

    var body: some View {
        ZStack {
            WaveBackground()
            VStack(spacing: 24) {
                Text("yoga nidra")
                    .font(Theme.sectionFont)
                    .foregroundStyle(Theme.lavender)
                    .padding(.top, 30)
                    .accessibilityIdentifier("nidraPhaseLabel")

                Spacer()

                if runner.source == .youtube {
                    YouTubeView(urlString: runner.youtubeURL)
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .padding(.horizontal, 20)
                        .frame(maxHeight: 420)
                } else {
                    Text(runner.currentNarration.isEmpty
                         ? "settle in… the waves are here"
                         : runner.currentNarration)
                        .font(.system(.title2, design: .serif).weight(.light))
                        .italic()
                        .foregroundStyle(Theme.moonlight)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                        .animation(.easeInOut(duration: 1.5), value: runner.currentNarration)
                        .accessibilityIdentifier("narrationLine")
                }

                Spacer()

                Text("I'll notice when you drift off")
                    .font(.footnote)
                    .foregroundStyle(Theme.periwinkle)

                Button {
                    runner.skipNidra()
                } label: {
                    Text("I'm already sleepy")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.lavender)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 28)
                        .overlay(Capsule().stroke(Theme.violet, lineWidth: 1))
                }
                .accessibilityIdentifier("skipNidra")

                Button("end session") {
                    runner.abort()
                    model.endSession()
                }
                .font(.footnote)
                .foregroundStyle(Theme.periwinkle.opacity(0.7))
                .accessibilityIdentifier("endSession")
                .padding(.bottom, 26)
            }
        }
    }
}
