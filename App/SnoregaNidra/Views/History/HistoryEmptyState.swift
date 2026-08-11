import Foundation
import SwiftUI

struct HistoryEmptyState: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 18) {
            moonAndWaves
                .frame(height: 190)
                .padding(.horizontal, 36)

            Text("your nights will gather here")
                .font(Theme.sectionFont)
                .foregroundStyle(Theme.moonlight)

            Text("Begin a night when you’re ready. Your sleep story stays quietly on this phone.")
                .font(Theme.bodyFont)
                .foregroundStyle(Theme.periwinkle)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 34)

            Button {
                model.route = .setup
            } label: {
                Text("record your first night")
                    .font(Theme.sectionFont)
                    .foregroundStyle(Theme.midnight)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 30)
                    .background(Capsule().fill(Theme.lavender))
            }
            .accessibilityIdentifier("recordFirstNight")
            .padding(.top, 4)
        }
        .accessibilityIdentifier("historyEmptyState")
    }

    private var moonAndWaves: some View {
        Canvas { context, size in
            context.addFilter(.blur(radius: 2.5))

            let moonSize = min(size.width, size.height) * 0.44
            let moonRect = CGRect(
                x: (size.width - moonSize) / 2,
                y: 4,
                width: moonSize,
                height: moonSize)
            for inset in stride(from: CGFloat(10), through: 0, by: -2.5) {
                context.fill(
                    Path(ellipseIn: moonRect.insetBy(dx: inset, dy: inset)),
                    with: .color(Theme.mist.opacity(0.10)))
            }
            context.fill(Path(ellipseIn: moonRect), with: .color(Theme.mist.opacity(0.52)))

            for index in 0..<4 {
                let baseline = size.height * (0.60 + CGFloat(index) * 0.09)
                var wave = Path()
                wave.move(to: CGPoint(x: -12, y: baseline))
                for x in stride(from: CGFloat(-12), through: size.width + 12, by: 4) {
                    let phase = Double(x / size.width) * Double.pi * 3.2 + Double(index)
                    let y = baseline + CGFloat(sin(phase)) * 10
                    wave.addLine(to: CGPoint(x: x, y: y))
                }
                context.stroke(
                    wave,
                    with: .color((index.isMultiple(of: 2) ? Theme.mist : Theme.periwinkle).opacity(0.42)),
                    style: StrokeStyle(lineWidth: 9 - CGFloat(index), lineCap: .round))
            }
        }
    }
}
