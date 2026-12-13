import SwiftUI

@main
struct MousecapeApp: App {
    @StateObject private var state: AppState

    init() {
        _state = StateObject(wrappedValue: MainActor.assumeIsolated { AppState() })
    }

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(state)
        }
        .defaultSize(width: 980, height: 640)

        Settings {
            SettingsView()
                .environmentObject(state)
        }
    }
}
