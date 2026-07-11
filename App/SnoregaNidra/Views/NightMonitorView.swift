import SwiftUI

/// The long quiet middle of the night: a near-black sea, a faint clock, and
/// nothing to disturb sleep. Tapping briefly reveals the controls.
struct NightMonitorView: View {
    @Environment(AppModel.self) private var model
    let runner: SessionRunner
    @State private var controlsVisible = false
    @State private var hideTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            WaveBackground(dimmed: true)

            VStack(spacing: 14) {
                Spacer()
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(context.date, format: .dateTime.hour().minute())
                        .font(.system(size: 40, weight: .ultraLight, design: .serif))
                        .foregroundStyle(Theme.periwinkle.opacity(0.35))
                        .monospacedDigit()
                }
                Text("listening to the night")
                    .font(.footnote)
                    .foregroundStyle(Theme.violet.opacity(0.8))
                    .accessibilityIdentifier("monitoringLabel")
                Image(systemName: "moon.stars.fill")
                    .foregroundStyle(Theme.indigo)
                Spacer()

                if controlsVisible {
                    Button("end session") {
                        runner.abort()
                    }
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.periwinkle.opacity(0.6))
                    .accessibilityIdentifier("endSessionNight")
                    .padding(.bottom, 40)
                    .transition(.opacity)
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation { controlsVisible = true }
            hideTask?.cancel()
            hideTask = Task {
                try? await Task.sleep(for: .seconds(8))
                guard !Task.isCancelled else { return }
                withAnimation { controlsVisible = false }
            }
        }
    }
}
