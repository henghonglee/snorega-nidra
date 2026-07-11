import SwiftUI

/// A circular wake-time dial: drag the glowing moon-pearl around the ring to
/// choose when to be woken. Snaps to 5-minute steps.
struct WakeDialView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
            let radius = size / 2 - 22

            ZStack {
                // Watery ring.
                Circle()
                    .stroke(
                        AngularGradient(
                            colors: [Theme.indigo, Theme.violet, Theme.periwinkle,
                                     Theme.lavender, Theme.violet, Theme.indigo],
                            center: .center),
                        style: StrokeStyle(lineWidth: 26, lineCap: .round))
                    .padding(22)
                    .blur(radius: 1.5)
                    .opacity(0.85)

                // Hour ticks.
                ForEach(0..<24, id: \.self) { hour in
                    Capsule()
                        .fill(Theme.mist.opacity(hour % 6 == 0 ? 0.8 : 0.3))
                        .frame(width: 2, height: hour % 6 == 0 ? 12 : 6)
                        .offset(y: -radius)
                        .rotationEffect(.degrees(Double(hour) / 24 * 360))
                }

                // Time display in the middle.
                VStack(spacing: 2) {
                    Image(systemName: "alarm")
                        .font(.footnote)
                        .foregroundStyle(Theme.periwinkle)
                    Text(model.wakeTimeLabel)
                        .font(.system(size: 44, weight: .ultraLight, design: .serif))
                        .foregroundStyle(Theme.moonlight)
                        .monospacedDigit()
                }

                // The draggable pearl.
                let angle = Double(model.wakeMinutes) / (24 * 60) * 2 * .pi - .pi / 2
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Theme.moonlight, Theme.lavender],
                            center: .center, startRadius: 1, endRadius: 14))
                    .frame(width: 26, height: 26)
                    .shadow(color: Theme.lavender.opacity(0.9), radius: 10)
                    .position(
                        x: center.x + cos(angle) * radius,
                        y: center.y + sin(angle) * radius)
            }
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let dx = value.location.x - center.x
                        let dy = value.location.y - center.y
                        var fraction = (atan2(dy, dx) + .pi / 2) / (2 * .pi)
                        if fraction < 0 { fraction += 1 }
                        let minutes = Int((fraction * 24 * 60 / 5).rounded()) * 5
                        model.wakeMinutes = minutes % (24 * 60)
                    }
            )
        }
        .accessibilityIdentifier("wakeDial")
    }
}
