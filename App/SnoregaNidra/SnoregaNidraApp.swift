import SwiftData
import SwiftUI

@main
struct SnoregaNidraApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark)
        }
        .modelContainer(for: SessionRecord.self)
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            switch model.route {
            case .home:
                HomeView()
            case .setup:
                SessionSetupView()
            case .session:
                SessionView()
            case .history:
                HistoryView()
            case .snoreAnalytics:
                SnoreAnalyticsView()
            }
        }
        .animation(.easeInOut(duration: 0.8), value: model.route)
    }
}
