import SwiftUI

/// The soft wake: the sea slowly warms from night indigo to dawn rose while
/// waves fade in. A slow upward swipe (or the button) ends the night.
struct WakeView: View {
    let runner: SessionRunner
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        ZStack {
            WaveBackground(dawnProgress: runner.dawnProgress)

            VStack(spacing: 20) {
                Spacer()
                Image(systemName: "sun.horizon.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(Theme.moonlight.opacity(0.4 + runner.dawnProgress * 0.6))
                Text("good morning")
                    .font(Theme.titleFont)
                    .foregroundStyle(Theme.moonlight)
                    .accessibilityIdentifier("wakeLabel")
                Text("the tide is bringing you back")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.mist)
                Spacer()

                VStack(spacing: 8) {
                    Image(systemName: "chevron.up")
                        .foregroundStyle(Theme.moonlight.opacity(0.8))
                    Text("swipe up when you're ready")
                        .font(.footnote)
                        .foregroundStyle(Theme.mist.opacity(0.8))
                }
                .offset(y: dragOffset)
                .padding(.bottom, 40)

                Button("I'm awake") {
                    runner.acknowledgeWake()
                }
                .font(Theme.sectionFont)
                .foregroundStyle(Theme.midnight)
                .padding(.vertical, 12)
                .padding(.horizontal, 40)
                .background(Capsule().fill(Theme.moonlight.opacity(0.9)))
                .accessibilityIdentifier("imAwake")
                .padding(.bottom, 30)
            }
        }
        .gesture(
            DragGesture()
                .onChanged { value in
                    dragOffset = max(-60, min(0, value.translation.height / 3))
                }
                .onEnded { value in
                    if value.translation.height < -120 {
                        runner.acknowledgeWake()
                    }
                    dragOffset = 0
                }
        )
    }
}
