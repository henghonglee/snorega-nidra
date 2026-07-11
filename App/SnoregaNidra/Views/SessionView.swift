import SnoregaNidraKit
import SwiftUI

/// Container for the whole night: switches UI as the engine walks through
/// nidra → monitoring → waking → completed, and overlays the battery alarm.
struct SessionView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            if let runner = model.runner {
                switch runner.phase {
                case .idle, .nidra:
                    NidraPlayerView(runner: runner)
                        .transition(.opacity)
                case .monitoring:
                    NightMonitorView(runner: runner)
                        .transition(.opacity)
                case .waking:
                    WakeView(runner: runner)
                        .transition(.opacity)
                case .completed:
                    MorningSummaryView(runner: runner)
                        .transition(.opacity)
                }

                if runner.batteryAlarmActive {
                    BatteryAlarmOverlay(runner: runner)
                }
            }
        }
        .animation(.easeInOut(duration: 1.2), value: model.runner?.phase)
    }
}

/// Full-screen, deliberately bright interruption: the phone must be plugged
/// in or the morning alarm may die with the battery.
struct BatteryAlarmOverlay: View {
    let runner: SessionRunner

    var body: some View {
        ZStack {
            Color.black.opacity(0.75).ignoresSafeArea()
            VStack(spacing: 20) {
                Image(systemName: "battery.25percent")
                    .font(.system(size: 64))
                    .foregroundStyle(.yellow)
                Text("Battery is almost empty")
                    .font(Theme.titleFont)
                    .foregroundStyle(.white)
                Text("Plug in your charger so I can keep watch and wake you on time.")
                    .font(Theme.bodyFont)
                    .foregroundStyle(Theme.mist)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                Button {
                    runner.dismissBatteryAlarm()
                } label: {
                    Text("It's plugged in")
                        .font(Theme.sectionFont)
                        .foregroundStyle(Theme.midnight)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 36)
                        .background(Capsule().fill(.yellow))
                }
                .accessibilityIdentifier("dismissBatteryAlarm")
            }
        }
    }
}
