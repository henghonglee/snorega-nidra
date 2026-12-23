import Foundation
import SnoregaNidraKit
import SwiftUI

enum Route: Hashable {
    case home, setup, session, history, snoreAnalytics
}

enum NidraSource: String, CaseIterable, Identifiable {
    case inApp
    case youtube

    var id: String { rawValue }
    var label: String {
        switch self {
        case .inApp: "Guided voice & waves"
        case .youtube: "YouTube"
        }
    }
}

/// Top-level app state: navigation, user settings, and the active session.
@MainActor @Observable
final class AppModel {
    var route: Route = .home

    /// Target wake time as minutes from midnight; persisted across launches.
    var wakeMinutes: Int {
        didSet { UserDefaults.standard.set(wakeMinutes, forKey: "wakeMinutes") }
    }
    var nidraSource: NidraSource {
        didSet { UserDefaults.standard.set(nidraSource.rawValue, forKey: "nidraSource") }
    }
    var youtubeURL: String {
        didSet { UserDefaults.standard.set(youtubeURL, forKey: "youtubeURL") }
    }

    var runner: SessionRunner?

    /// UI-test hook: `-simulatedNight` replaces live sensors with a scripted
    /// night that plays out in about a minute.
    /// Also enabled by the `simulatedNight` UserDefaults flag, the
    /// `SIMULATED_NIGHT=1` environment variable, or the Setup screen toggle,
    /// for installs that cannot pass launch arguments. Default stays live sensors.
    var simulatedNight: Bool = {
        let info = ProcessInfo.processInfo
        return info.arguments.contains("-simulatedNight")
            || UserDefaults.standard.bool(forKey: "simulatedNight")
            || info.environment["SIMULATED_NIGHT"] == "1"
    }() {
        didSet { UserDefaults.standard.set(simulatedNight, forKey: "simulatedNight") }
    }

    init() {
        let defaults = UserDefaults.standard
        wakeMinutes = defaults.object(forKey: "wakeMinutes") as? Int ?? 7 * 60
        nidraSource = NidraSource(rawValue: defaults.string(forKey: "nidraSource") ?? "") ?? .inApp
        youtubeURL = defaults.string(forKey: "youtubeURL") ?? ""
    }

    /// The next occurrence of the chosen wake time.
    var targetWakeDate: Date {
        let calendar = Calendar.current
        let now = Date()
        var components = calendar.dateComponents([.year, .month, .day], from: now)
        components.hour = wakeMinutes / 60
        components.minute = wakeMinutes % 60
        let today = calendar.date(from: components) ?? now
        // The wake must be far enough away to fit a wake window.
        return today > now.addingTimeInterval(31 * 60)
            ? today
            : calendar.date(byAdding: .day, value: 1, to: today) ?? today
    }

    var wakeTimeLabel: String {
        String(format: "%d:%02d", wakeMinutes / 60, wakeMinutes % 60)
    }

    func beginSession() {
        let config: SleepSessionConfig
        if simulatedNight {
            // Compressed virtual night for UI tests: epochs arrive every 40 ms.
            config = SleepSessionConfig(targetWakeTime: Date().addingTimeInterval(7 * 3600))
        } else {
            config = SleepSessionConfig(targetWakeTime: targetWakeDate)
        }
        let runner = SessionRunner(
            config: config,
            source: nidraSource,
            youtubeURL: youtubeURL,
            simulated: simulatedNight)
        self.runner = runner
        route = .session
        runner.start()
    }

    func endSession() {
        runner?.tearDown()
        runner = nil
        route = .home
    }
}
