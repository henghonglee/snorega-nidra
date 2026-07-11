import SnoregaNidraKit
import SwiftUI

/// Watercolor hypnogram: a flowing band whose height follows sleep depth
/// (awake high, deep low), with snore ticks along the bottom.
struct HypnogramChartView: View {
    let report: SleepSessionReport

    var body: some View {
        Canvas { canvas, size in
            guard let first = report.hypnogram.first else { return }
            let start = first.start
            let total = report.wakeTime.timeIntervalSince(start)
            guard total > 0 else { return }

            func x(_ date: Date) -> CGFloat {
                CGFloat(date.timeIntervalSince(start) / total) * size.width
            }
            func y(_ stage: SleepStage) -> CGFloat {
                switch stage {
                case .awake: size.height * 0.18
                case .light: size.height * 0.50
                case .deep: size.height * 0.80
                }
            }

            // Depth line with smoothed steps.
            var path = Path()
            path.move(to: CGPoint(x: 0, y: y(first.stage)))
            for (index, entry) in report.hypnogram.enumerated() {
                let xPos = x(entry.start)
                let yPos = y(entry.stage)
                if index > 0 {
                    let previous = report.hypnogram[index - 1]
                    path.addCurve(
                        to: CGPoint(x: xPos, y: yPos),
                        control1: CGPoint(x: xPos - 8, y: y(previous.stage)),
                        control2: CGPoint(x: xPos - 8, y: yPos))
                }
                path.addLine(to: CGPoint(x: xPos, y: yPos))
            }
            path.addLine(to: CGPoint(x: size.width, y: y(report.hypnogram.last!.stage)))

            // Filled wash below the line.
            var fill = path
            fill.addLine(to: CGPoint(x: size.width, y: size.height))
            fill.addLine(to: CGPoint(x: 0, y: size.height))
            fill.closeSubpath()
            canvas.fill(
                fill,
                with: .linearGradient(
                    Gradient(colors: [Theme.periwinkle.opacity(0.45), Theme.indigo.opacity(0.1)]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: size.height)))
            canvas.stroke(path, with: .color(Theme.lavender), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

            // Snore ticks.
            for event in report.snoreEvents {
                let rect = CGRect(
                    x: x(event.start), y: size.height - 6,
                    width: max(3, x(event.end) - x(event.start)), height: 4)
                canvas.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(Theme.dawnRose))
            }
        }
        .overlay(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 26) {
                Text("awake").font(.caption2).foregroundStyle(Theme.mist.opacity(0.7))
                Text("light").font(.caption2).foregroundStyle(Theme.mist.opacity(0.7))
                Text("deep").font(.caption2).foregroundStyle(Theme.mist.opacity(0.7))
            }
            .padding(.leading, 4)
            .padding(.top, 6)
        }
    }
}
