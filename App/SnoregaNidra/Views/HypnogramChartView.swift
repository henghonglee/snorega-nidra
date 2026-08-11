import SnoregaNidraKit
import SwiftUI

/// Watercolor hypnogram: a stepped band whose height follows sleep depth
/// (awake high, deep low), with snore ticks along the bottom.
struct HypnogramChartView: View {
    let report: SleepSessionReport
    var showsStageLabels = true
    var showsStageGuides = false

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

            if showsStageGuides {
                for stage in [SleepStage.awake, .light, .deep] {
                    var guide = Path()
                    guide.move(to: CGPoint(x: 0, y: y(stage)))
                    guide.addLine(to: CGPoint(x: size.width, y: y(stage)))
                    canvas.stroke(
                        guide,
                        with: .color(Theme.periwinkle.opacity(0.2)),
                        style: StrokeStyle(lineWidth: 0.5, dash: [3, 4]))
                }
            }

            // Each stage run gets a flat plateau and a square vertical riser.
            // Preserve at least 2.5pt per run when the chart is wide enough so
            // even a single 30-second epoch remains visible.
            var path = Path()
            path.move(to: CGPoint(x: 0, y: y(first.stage)))
            let plateauFloor = min(2.5, size.width / CGFloat(max(report.hypnogram.count, 1)))
            var previousX: CGFloat = 0
            var previousY = y(first.stage)
            for index in report.hypnogram.indices.dropFirst() {
                let entry = report.hypnogram[index]
                let remainingRuns = report.hypnogram.count - index
                let latestX = size.width - CGFloat(remainingRuns) * plateauFloor
                let xPos = min(max(x(entry.start), previousX + plateauFloor), latestX)
                let yPos = y(entry.stage)
                path.addLine(to: CGPoint(x: xPos, y: previousY))
                path.addLine(to: CGPoint(x: xPos, y: yPos))
                previousX = xPos
                previousY = yPos
            }
            path.addLine(to: CGPoint(x: size.width, y: previousY))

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
            canvas.stroke(
                path,
                with: .color(Theme.lavender),
                style: StrokeStyle(lineWidth: 2.5, lineCap: .butt, lineJoin: .miter))

            // Snore ticks.
            for event in report.snoreEvents {
                let rect = CGRect(
                    x: x(event.start), y: size.height - 6,
                    width: max(3, x(event.end) - x(event.start)), height: 4)
                canvas.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(Theme.dawnRose))
            }
        }
        .overlay(alignment: .topLeading) {
            if showsStageLabels {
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
}
