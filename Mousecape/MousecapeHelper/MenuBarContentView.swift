//
//  MenuBarContentView.swift
//  MousecapeHelper
//
//  Created by Claude Code on 2026-03-06.
//

import MousecapeEngine
import SwiftUI
import AppKit
import Combine

// Observable state manager for cursor name
@MainActor
class CursorState: ObservableObject {
    @Published var currentCapeName: String = ""
    @Published var appearanceCursorsEnabled: Bool = false
    private var observer: NSObjectProtocol?
    private var cfObserverContext: UnsafeMutableRawPointer?

    init() {
        // Store observer context for CFNotificationCenter
        cfObserverContext = Unmanaged.passUnretained(self).toOpaque()

        // Initial refresh
        refresh()

        // Listen for preference changes from main app
        observer = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.sdmj76.Mousecape.cursorChanged"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }

        // Also listen for CFPreferences changes
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            cfObserverContext,
            { _, observer, _, _, _ in
                guard let observer = observer else { return }
                let state = Unmanaged<CursorState>.fromOpaque(observer).takeUnretainedValue()
                Task { @MainActor in
                    state.refresh()
                }
            },
            "com.sdmj76.Mousecape.preferencesChanged" as CFString,
            nil,
            .deliverImmediately
        )
    }

    deinit {
        if let observer = observer {
            DistributedNotificationCenter.default().removeObserver(observer)
        }
        if let context = cfObserverContext {
            CFNotificationCenterRemoveObserver(
                CFNotificationCenterGetDarwinNotifyCenter(),
                context,
                CFNotificationName("com.sdmj76.Mousecape.preferencesChanged" as CFString),
                nil
            )
        }
    }

    func refresh() {
        // Use CFPreferences API with kCFPreferencesAnyHost (same as main app)
        let value = CFPreferencesCopyValue(
            "MCAppliedCursor" as CFString,
            "com.sdmj76.Mousecape" as CFString,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )

        if let capeIdentifier = value as? String {
            // Extract cape name from identifier
            let components = capeIdentifier.split(separator: ".")
            if let lastName = components.last {
                currentCapeName = String(lastName)
            } else {
                currentCapeName = capeIdentifier
            }
        } else {
            currentCapeName = ""
        }

        let domain = "com.sdmj76.Mousecape" as CFString
        appearanceCursorsEnabled = (CFPreferencesCopyValue("MCAppearanceCursorsEnabled" as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? NSNumber)?.boolValue ?? false
    }

    func setAppearanceCursorsEnabled(_ enabled: Bool) {
        MCSetPreferenceValue(NSNumber(value: enabled), "MCAppearanceCursorsEnabled")
        appearanceCursorsEnabled = enabled
    }

}

/// Copies themes bundled in the main app (Contents/Resources/BundledThemes)
/// into the user's cape library on first launch. Existing files are never
/// overwritten, so user edits and duplicates are preserved.
func seedBundledThemesIfNeeded() {
    let seeded = CFPreferencesCopyValue(
        "MCSeededBundledThemes" as CFString,
        "com.sdmj76.Mousecape" as CFString,
        kCFPreferencesCurrentUser,
        kCFPreferencesAnyHost
    ) as? Bool ?? false
    guard !seeded else { return }
    let helperURL = Bundle.main.bundleURL
    let mainAppURL = helperURL
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
    let bundledDir = mainAppURL.appendingPathComponent("Contents/Resources/BundledThemes")
    let fm = FileManager.default
    guard let files = try? fm.contentsOfDirectory(at: bundledDir, includingPropertiesForKeys: nil) else { return }
    let capesDir = fm.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Mousecape/capes")
    try? fm.createDirectory(at: capesDir, withIntermediateDirectories: true)
    for src in files where src.pathExtension.lowercased() == "cape" {
        // Name by internal Identifier: the daemon resolves "<Identifier>.cape".
        var fileName = src.lastPathComponent
        if let plist = NSDictionary(contentsOf: src),
           let identifier = plist["Identifier"] as? String,
           !identifier.isEmpty, !identifier.contains("/"), !identifier.contains(":") {
            fileName = identifier + ".cape"
        }
        let dest = capesDir.appendingPathComponent(fileName)
        if !fm.fileExists(atPath: dest.path) {
            try? fm.copyItem(at: src, to: dest)
        }
    }
    CFPreferencesSetValue(
        "MCSeededBundledThemes" as CFString,
        true as CFPropertyList,
        "com.sdmj76.Mousecape" as CFString,
        kCFPreferencesCurrentUser,
        kCFPreferencesAnyHost
    )
    CFPreferencesAppSynchronize("com.sdmj76.Mousecape" as CFString)
}

struct MenuBarContentView: View {
    @EnvironmentObject var cursorState: CursorState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Display current cape name if available
            if !cursorState.currentCapeName.isEmpty {
                Text(String(localized: "Current Cursor: \(cursorState.currentCapeName)"))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                Divider()
            }

            Divider()

            Toggle(String(localized: "Separate Light & Dark Cursors"), isOn: Binding(
                get: { cursorState.appearanceCursorsEnabled },
                set: { cursorState.setAppearanceCursorsEnabled($0) }
            ))
            .padding(.horizontal, 12)
            .padding(.vertical, 2)

            if cursorState.appearanceCursorsEnabled {
                Text(String(localized: "Pick per-mode cursors in the main window."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 2)
            }

            Divider()

            Button(String(localized: "Open Mousecape")) {
                openMainApp()
            }
            .keyboardShortcut("o", modifiers: .command)

            Button(String(localized: "Settings\u{2026}")) {
                openSettings()
            }
            .keyboardShortcut(",", modifiers: .command)

            Divider()

            Button(String(localized: "Reset Cursors")) {
                resetCursors()
            }

            Divider()

            Button(String(localized: "Quit Mousecape")) {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        }
    }

    private func openMainApp() {
        // Helper is located at: Mousecape.app/Contents/Library/LoginItems/MousecapeHelper.app
        // Navigate up to find main app: MousecapeHelper.app -> LoginItems -> Library -> Contents -> Mousecape.app
        let helperURL = Bundle.main.bundleURL
        let mainAppURL = helperURL
            .deletingLastPathComponent() // Remove MousecapeHelper.app -> LoginItems/
            .deletingLastPathComponent() // Remove LoginItems/ -> Library/
            .deletingLastPathComponent() // Remove Library/ -> Contents/
            .deletingLastPathComponent() // Remove Contents/ -> Mousecape.app/

        NSWorkspace.shared.open(mainAppURL)
    }

    private func openSettings() {
        openMainApp()
        // Main app registers for this after launch; post twice to cover launch latency.
        for delay in [0.6, 1.8] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                DistributedNotificationCenter.default().postNotificationName(
                    NSNotification.Name("com.sdmj76.Mousecape.openSettings"),
                    object: nil
                )
            }
        }
    }

    private func resetCursors() {
        ResetCursorsToDefault()
        cursorState.currentCapeName = "" // Clear display
        cursorState.refresh() // Refresh after reset
    }
}

#Preview {
    MenuBarContentView()
}
