import SwiftUI

/// The app's watercolor palette: deep indigo night seas through violet and
/// periwinkle, warming toward dawn lavender for the wake ramp.
enum Theme {
    static let midnight = Color(red: 0.08, green: 0.08, blue: 0.20)
    static let indigo = Color(red: 0.13, green: 0.14, blue: 0.33)
    static let violet = Color(red: 0.29, green: 0.22, blue: 0.51)
    static let periwinkle = Color(red: 0.45, green: 0.43, blue: 0.75)
    static let lavender = Color(red: 0.65, green: 0.60, blue: 0.88)
    static let mist = Color(red: 0.80, green: 0.78, blue: 0.94)
    static let dawnRose = Color(red: 0.78, green: 0.55, blue: 0.71)
    static let moonlight = Color(red: 0.92, green: 0.91, blue: 0.98)

    /// Main night-sky wash.
    static let nightWash = LinearGradient(
        colors: [midnight, indigo, violet],
        startPoint: .top, endPoint: .bottom)

    /// Dawn wash for the wake ramp; blended in over the night wash.
    static let dawnWash = LinearGradient(
        colors: [violet, dawnRose, lavender],
        startPoint: .top, endPoint: .bottom)

    static let titleFont = Font.system(.largeTitle, design: .serif).weight(.light)
    static let sectionFont = Font.system(.title3, design: .serif).weight(.light)
    static let bodyFont = Font.system(.body, design: .rounded)
}
