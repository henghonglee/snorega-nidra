import SwiftUI

/// Layered, slowly drifting sine waves with soft blur — the watercolor sea
/// that lives behind every screen. `dimmed` drops it to a near-black night
/// version; `dawnProgress` (0...1) blends toward the dawn palette.
struct WaveBackground: View {
    var dimmed = false
    var dawnProgress: Double = 0

    // indigo, violet, periwinkle, lavender → violet, dawnRose, lavender, mist
    private static let nightRGB: [(Double, Double, Double)] = [
        (0.13, 0.14, 0.33), (0.29, 0.22, 0.51), (0.45, 0.43, 0.75), (0.65, 0.60, 0.88),
    ]
    private static let dawnRGB: [(Double, Double, Double)] = [
        (0.29, 0.22, 0.51), (0.78, 0.55, 0.71), (0.65, 0.60, 0.88), (0.80, 0.78, 0.94),
    ]

    var body: some View {
        ZStack {
            Theme.nightWash
            Theme.dawnWash.opacity(dawnProgress)

            TimelineView(.animation(minimumInterval: 1 / 20)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                Canvas { canvas, size in
                    for layer in 0..<4 {
                        let layerFraction = Double(layer) / 3
                        let baseline = size.height * (0.45 + 0.16 * Double(layer))
                        let amplitude = size.height * 0.05 * (1 + layerFraction)
                        let speed = 0.05 + 0.03 * Double(layer)
                        let wavelength = size.width / (1.2 + 0.6 * Double(layer))

                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: size.height))
                        for x in stride(from: 0.0, through: size.width, by: 4) {
                            let phase = t * speed * 2 * .pi
                            let y = baseline
                                + amplitude * sin(x / wavelength * 2 * .pi + phase)
                                + amplitude * 0.4 * sin(x / wavelength * 5.1 * .pi + phase * 1.7)
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                        path.addLine(to: CGPoint(x: size.width, y: size.height))
                        path.closeSubpath()

                        // RGB lerp night → dawn (Color.mix requires iOS 18).
                        let night = Self.nightRGB[layer]
                        let dawn = Self.dawnRGB[layer]
                        let color = Color(
                            red: night.0 + (dawn.0 - night.0) * dawnProgress,
                            green: night.1 + (dawn.1 - night.1) * dawnProgress,
                            blue: night.2 + (dawn.2 - night.2) * dawnProgress)
                        canvas.fill(path, with: .color(color.opacity(0.16 + 0.06 * layerFraction)))
                    }
                }
                .blur(radius: 14)
            }

            if dimmed {
                Color.black.opacity(0.88)
            }
        }
        .ignoresSafeArea()
    }
}
