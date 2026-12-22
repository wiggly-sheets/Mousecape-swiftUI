import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(openSettings),
            name: NSNotification.Name("com.sdmj76.Mousecape.openSettings"),
            object: nil
        )
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        NSApp.activate(ignoringOtherApps: true)
        for window in NSApp.windows where window.canBecomeMain {
            window.makeKeyAndOrderFront(nil)
        }
    }

    @objc private func openSettings() {
        DispatchQueue.main.async {
            MainActor.assumeIsolated { SettingsOpener.shared.request() }
        }
    }
}

/// Bumps `count` when the helper asks to open Settings; MainView observes
/// the change and calls the SwiftUI openSettings environment action.
@MainActor
final class SettingsOpener: ObservableObject {
    static let shared = SettingsOpener()
    @Published private(set) var count = 0

    func request() { count += 1 }
}

@main
struct MousecapeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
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
