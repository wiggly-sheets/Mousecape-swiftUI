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

nonisolated struct MenuBarCape: Identifiable, Hashable, Sendable {
    let identifier: String
    let name: String
    let path: String

    var id: String { identifier }
}

// Observable state manager for cursor name
@MainActor
class CursorState: ObservableObject {
    @Published var currentCapeName: String = ""
    @Published var currentCapeIdentifier: String?
    @Published var installedCapes: [MenuBarCape] = []
    @Published var applyingCapeIdentifier: String?
    @Published var appearanceCursorsEnabled: Bool = false
    private var observer: NSObjectProtocol?
    private var cfObserverContext: UnsafeMutableRawPointer?
    private var refreshTask: Task<Void, Never>?
    private var applyToken = 0
    private let domain = "com.sdmj76.Mousecape" as CFString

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
        CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        let value = CFPreferencesCopyValue(
            "MCAppliedCursor" as CFString,
            domain,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        )

        if let capeIdentifier = value as? String {
            currentCapeIdentifier = capeIdentifier
            if let cape = installedCapes.first(where: { $0.identifier == capeIdentifier }) {
                currentCapeName = cape.name
            } else {
                currentCapeName = Self.displayName(fromIdentifier: capeIdentifier)
            }
        } else {
            currentCapeIdentifier = nil
            currentCapeName = ""
        }

        appearanceCursorsEnabled = (CFPreferencesCopyValue("MCAppearanceCursorsEnabled" as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? NSNumber)?.boolValue ?? false

        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            let capes = await Task.detached(priority: .utility) {
                Self.loadInstalledCapes()
            }.value
            guard let self, !Task.isCancelled else { return }
            if self.installedCapes != capes {
                self.installedCapes = capes
            }
            if let id = self.currentCapeIdentifier {
                if let cape = capes.first(where: { $0.identifier == id }) {
                    self.currentCapeName = cape.name
                } else {
                    self.currentCapeName = Self.displayName(fromIdentifier: id)
                }
            }
        }
    }

    func setAppearanceCursorsEnabled(_ enabled: Bool) {
        MCSetPreferenceValue(NSNumber(value: enabled), "MCAppearanceCursorsEnabled")
        appearanceCursorsEnabled = enabled
    }

    func applyCape(_ cape: MenuBarCape) {
        applyToken += 1
        let token = applyToken
        applyingCapeIdentifier = cape.identifier

        Task { @MainActor [weak self] in
            await Task.detached(priority: .utility) {
                guard mcCapeContainsLongAnimationAtPathImpl(cape.path as NSString) else { return }
                if MCIPCachedRegistrationStatus() == nil {
                    _ = MCIPCRegistrationStatus(false)
                }
            }.value

            guard let self, self.applyToken == token else { return }
            let current = CFPreferencesCopyValue(
                "MCAppliedCursor" as CFString,
                self.domain,
                kCFPreferencesCurrentUser,
                kCFPreferencesAnyHost
            ) as? String

            let success: Bool
            if current == cape.identifier {
                success = applyCapeAtPathReapplyImpl(cape.path as NSString)
            } else {
                success = applyCapeAtPathImpl(cape.path as NSString)
            }
            self.applyingCapeIdentifier = nil

            if success {
                self.updateAppearanceBindingsIfNeeded(for: cape)
                self.currentCapeIdentifier = cape.identifier
                self.currentCapeName = cape.name
            } else {
                debugLog("Failed to apply cape from menu bar: \(cape.path)")
            }
            self.refresh()
        }
    }

    private func updateAppearanceBindingsIfNeeded(for cape: MenuBarCape) {
        guard appearanceCursorsEnabled else { return }
        MCSetPreferenceValue(cape.identifier as NSString, "MCBaseCursor")
        let isDark = UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
            || NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        MCSetPreferenceValue(cape.identifier as NSString, isDark ? "MCDarkCursor" : "MCLightCursor")
    }

    func resetCursors() {
        applyToken += 1
        applyingCapeIdentifier = nil
        ResetCursorsToDefault()
        currentCapeIdentifier = nil
        currentCapeName = ""
        refresh()
    }

    nonisolated static func loadInstalledCapes() -> [MenuBarCape] {
        let fm = FileManager.default
        guard let capesDir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Mousecape", isDirectory: true)
            .appendingPathComponent("capes", isDirectory: true),
              let urls = try? fm.contentsOfDirectory(at: capesDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        else { return [] }

        var capes: [MenuBarCape] = []
        for url in urls where url.pathExtension.lowercased() == "cape" {
            let identifier = url.deletingPathExtension().lastPathComponent
            var name: String?
            if let dict = NSDictionary(contentsOf: url),
               let raw = dict["CapeName"] as? String {
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { name = trimmed }
            }
            capes.append(MenuBarCape(identifier: identifier,
                                     name: name ?? displayName(fromIdentifier: identifier),
                                     path: url.path))
        }
        return capes.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    nonisolated static func displayName(fromIdentifier identifier: String) -> String {
        identifier.split(separator: ".").last.map(String.init) ?? identifier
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

            Menu(String(localized: "Switch Cursor")) {
                if cursorState.installedCapes.isEmpty {
                    Text(String(localized: "No Capes"))
                } else {
                    ForEach(cursorState.installedCapes) { cape in
                        Toggle(isOn: Binding(
                            get: { cursorState.currentCapeIdentifier == cape.identifier },
                            set: { _ in cursorState.applyCape(cape) }
                        )) {
                            Text(cape.name)
                        }
                        .disabled(cursorState.applyingCapeIdentifier == cape.identifier)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 2)

            if let applying = cursorState.applyingCapeIdentifier {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text(String(localized: "Applying \(applying)…"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 2)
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

            Button(String(localized: "Settings…")) {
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
        cursorState.resetCursors()
    }
}

#Preview {
    MenuBarContentView()
}
