import AppKit
import MousecapeEngine
import Combine
import Foundation
import Security
import ServiceManagement
import UniformTypeIdentifiers

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var capes: [Cape] = []
    @Published var selectedCapeID: String?
    @Published var appliedIdentifier: String?
    @Published var searchText = ""
    @Published var alertMessage: String?

    @Published private(set) var scale: Double = 1
    @Published private(set) var handedness: Handedness = .right
    @Published var appearanceEnabled = false
    @Published var lightCursorStem = ""
    @Published var darkCursorStem = ""
    @Published var launchHelperWithApp = true
    @Published var showMenuBarIcon = true
    @Published var cursorShadow = false
    @Published var padCursorCanvas = true
    @Published private(set) var pointerColorCustomized = false

    init() {
        DirectoryLocations.ensureCapesDirectory()
        seedBundledThemes()
        reload()
        refreshPreferences()
        refreshPointerColorState()
    }

    // MARK: - Library

    var filteredCapes: [Cape] {
        guard !searchText.isEmpty else { return capes }
        return capes.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
                || $0.author.localizedCaseInsensitiveContains(searchText)
                || $0.identifier.localizedCaseInsensitiveContains(searchText)
        }
    }

    var selectedCape: Cape? {
        capes.first(where: { $0.id == selectedCapeID })
    }

    func reload() {
        DirectoryLocations.ensureCapesDirectory()
        capes = CursorLibrary.scan(directory: DirectoryLocations.capesDirectory)
        if let selectedCapeID, capes.contains(where: { $0.id == selectedCapeID }) {
            // keep selection
        } else {
            selectedCapeID = capes.first?.id
        }
        appliedIdentifier = UserPreferences.appliedCursor
    }

    func seedBundledThemes() {
        guard !UserPreferences.seededBundledThemes else { return }
        guard let source = DirectoryLocations.bundledThemesDirectory,
              let files = try? FileManager.default.contentsOfDirectory(at: source, includingPropertiesForKeys: nil)
        else { return }
        let destination = DirectoryLocations.capesDirectory
        try? FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        for file in files where file.pathExtension.lowercased() == "cape" {
            let target = destination.appendingPathComponent(libraryFileName(for: file))
            if !FileManager.default.fileExists(atPath: target.path) {
                try? FileManager.default.copyItem(at: file, to: target)
            }
        }
        UserPreferences.seededBundledThemes = true
    }

    // MARK: - Preferences

    func refreshPreferences() {
        appliedIdentifier = UserPreferences.appliedCursor
        scale = max(UserPreferences.cursorScale ?? Double(defaultCursorScale()), 0.5)
        handedness = Handedness(boolValue: UserPreferences.handednessLeft)
        appearanceEnabled = UserPreferences.appearanceCursorsEnabled
        lightCursorStem = UserPreferences.lightCursor ?? ""
        darkCursorStem = UserPreferences.darkCursor ?? ""
        launchHelperWithApp = UserPreferences.launchHelperWithApp
        showMenuBarIcon = UserPreferences.showMenuBarIcon
        cursorShadow = UserPreferences.cursorShadow
        if let padOverride = UserPreferences.padCursorCanvas {
            padCursorCanvas = padOverride
        } else {
            padCursorCanvas = mcShouldPadCursorCanvasImpl()
        }
        syncHelperRegistration(showErrors: false)
    }

    func refreshPointerColorState() {
        pointerColorCustomized = SystemPointerPreferences.isPointerColorCustomized
    }

    func openPointerColorSettings() {
        NSWorkspace.shared.open(SystemPointerPreferences.settingsURL)
    }

    func setScale(_ value: Double) {
        let clamped = max(value, 0.5)
        scale = clamped
        _ = setCursorScale(Float(clamped))
        UserPreferences.cursorScale = clamped
        reapplyCurrent()
    }

    func setHandedness(_ value: Handedness) {
        handedness = value
        UserPreferences.handednessLeft = value.boolValue
        reapplyCurrent()
    }

    func setAppearanceEnabled(_ value: Bool) {
        appearanceEnabled = value
        UserPreferences.appearanceCursorsEnabled = value
    }

    func setLightCursorStem(_ value: String) {
        lightCursorStem = value
        UserPreferences.lightCursor = value.isEmpty ? nil : value
    }

    func setDarkCursorStem(_ value: String) {
        darkCursorStem = value
        UserPreferences.darkCursor = value.isEmpty ? nil : value
    }

    func setCursorShadow(_ value: Bool) {
        cursorShadow = value
        UserPreferences.cursorShadow = value
        reapplyCurrent()
    }

    func setPadCursorCanvas(_ value: Bool) {
        padCursorCanvas = value
        UserPreferences.padCursorCanvas = value
        reapplyCurrent()
    }

    func setLaunchHelper(_ value: Bool) {
        launchHelperWithApp = value
        UserPreferences.launchHelperWithApp = value
        syncHelperRegistration(showErrors: true, userInitiated: true)
    }

    func setShowMenuBarIcon(_ value: Bool) {
        showMenuBarIcon = value
        UserPreferences.showMenuBarIcon = value
        DistributedNotificationCenter.default().postNotificationName(
            NSNotification.Name("com.sdmj76.Mousecape.menuBarVisibilityChanged"),
            object: nil
        )
    }

    private static func codeCDHash(at url: URL) -> String? {
        var staticCode: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, SecCSFlags(), &staticCode) == errSecSuccess,
              let staticCode else { return nil }
        var information: CFDictionary?
        guard SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &information) == errSecSuccess,
              let info = information as? [String: Any],
              let hash = info[kSecCodeInfoUnique as String] as? Data else { return nil }
        return hash.map { String(format: "%02x", $0) }.joined()
    }

    private func helperBuildFingerprint() -> String? {
        let appURL = Bundle.main.bundleURL
        let helperURL = appURL.appendingPathComponent("Contents/Library/LoginItems/MousecapeHelper.app")
        guard let appHash = Self.codeCDHash(at: appURL),
              let helperHash = Self.codeCDHash(at: helperURL) else { return nil }
        return "\(appURL.path)|\(appHash)|\(helperHash)"
    }

    private func syncHelperRegistration(showErrors: Bool, userInitiated: Bool = false) {
        let service = SMAppService.loginItem(identifier: "com.sdmj76.MousecapeHelper")
        let currentFingerprint = helperBuildFingerprint()
        let storedFingerprint = UserPreferences.helperLoginItemBuildFingerprint

        do {
            if launchHelperWithApp {
                if storedFingerprint != nil, currentFingerprint != storedFingerprint {
                    // Ad-hoc builds change CDHash; SMAppService pins the old one.
                    try service.unregister()
                    try service.register()
                    if let currentFingerprint {
                        UserPreferences.helperLoginItemBuildFingerprint = currentFingerprint
                    }
                    return
                }

                if !userInitiated, storedFingerprint != nil,
                   service.status == .notRegistered || service.status == .notFound {
                    launchHelperWithApp = false
                    UserPreferences.launchHelperWithApp = false
                    UserPreferences.helperLoginItemBuildFingerprint = nil
                    return
                }

                if service.status != .enabled {
                    try service.register()
                }
                if let currentFingerprint {
                    UserPreferences.helperLoginItemBuildFingerprint = currentFingerprint
                }
            } else {
                if service.status != .notRegistered && service.status != .notFound {
                    try service.unregister()
                }
                UserPreferences.helperLoginItemBuildFingerprint = nil
            }
        } catch {
            if showErrors {
                alertMessage = "Could not update menu-bar helper login item: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Apply / reset

    func apply(_ cape: Cape) {
        if applyCapeAtPath(cape.fileURL.path) {
            UserPreferences.baseCursor = cape.fileStem
            if appearanceEnabled {
                if NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua {
                    setDarkCursorStem(cape.fileStem)
                } else {
                    setLightCursorStem(cape.fileStem)
                }
            }
            appliedIdentifier = UserPreferences.appliedCursor ?? cape.identifier
        } else {
            alertMessage = "Failed to apply \(cape.name)."
        }
    }

    func reset() {
        UserPreferences.baseCursor = nil
        setLightCursorStem("")
        setDarkCursorStem("")
        appliedIdentifier = nil
        resetAllCursors()
    }

    func reapplyCurrent() {
        guard let appliedIdentifier,
              let cape = capes.first(where: { $0.identifier == appliedIdentifier })
        else { return }
        _ = applyCapeAtPathReapply(cape.fileURL.path)
    }

    // MARK: - File operations

    func delete(_ cape: Cape) {
        let wasApplied = cape.identifier == appliedIdentifier
        do {
            try FileManager.default.removeItem(at: cape.fileURL)
        } catch {
            alertMessage = error.localizedDescription
            return
        }
        if wasApplied {
            resetAllCursors()
            appliedIdentifier = nil
        }
        if cape.fileStem == lightCursorStem { setLightCursorStem("") }
        if cape.fileStem == darkCursorStem { setDarkCursorStem("") }
        reload()
    }

    func duplicate(_ cape: Cape) {
        let destination = uniqueDestination(stem: cape.fileStem + " copy")
        do {
            try FileManager.default.copyItem(at: cape.fileURL, to: destination)
            if var copy = CursorLibrary.load(url: destination) {
                copy.identifier = (destination.lastPathComponent as NSString).deletingPathExtension
                copy.fileURL = destination
                try CursorLibrary.save(copy, to: destination)
            }
        } catch {
            alertMessage = error.localizedDescription
            return
        }
        reload()
        selectedCapeID = destination.path
    }

    func export(_ cape: Cape) {
        let panel = NSSavePanel()
        panel.title = "Export Cape"
        panel.nameFieldStringValue = cape.fileURL.lastPathComponent
        panel.allowedContentTypes = [UTType(filenameExtension: "cape") ?? .data]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
            try FileManager.default.copyItem(at: cape.fileURL, to: url)
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    func importPanel() {
        let panel = NSOpenPanel()
        panel.title = "Import Cursors"
        panel.prompt = "Import"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = ["cape", "cur", "ani", "inf", "cursor", "svg", "png", "jpg", "jpeg", "gif", "tiff", "heic", "webp", "bmp"]
            .map { UTType(filenameExtension: $0) ?? .data }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        handleOpen(url)
    }

    func handleOpen(_ url: URL) {
        DirectoryLocations.ensureCapesDirectory()
        let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
        if isDirectory {
            importFolder(url)
            return
        }
        do {
            let result = try importOne(url)
            if let duplicateName = removeIfDuplicate(destination: result.destination, knownHashes: libraryContentHashes()) {
                reload()
                alertMessage = "Already in library (identical cursors): \(duplicateName)"
                return
            }
            reload()
            selectedCapeID = capes.first(where: { $0.fileURL == result.destination })?.id
            if !result.warnings.isEmpty {
                alertMessage = result.warnings.joined(separator: "\n")
            }
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func libraryContentHashes(excluding excludedPath: String? = nil) -> Set<String> {
        var hashes = Set<String>()
        for cape in capes where cape.fileURL.path != excludedPath {
            hashes.insert(CursorLibrary.contentHash(of: cape))
        }
        return hashes
    }

    private func removeIfDuplicate(destination: URL, knownHashes: Set<String>) -> String? {
        guard let imported = CursorLibrary.load(url: destination) else { return nil }
        guard knownHashes.contains(CursorLibrary.contentHash(of: imported)) else { return nil }
        try? FileManager.default.removeItem(at: destination)
        return imported.name
    }

    private func importFolder(_ folder: URL) {
        let candidates = CursorLibrary.batchCandidates(in: folder)
        guard !candidates.isEmpty else {
            alertMessage = "No importable cursor files found in \(folder.lastPathComponent)."
            return
        }
        let extensions = Set(candidates.map { $0.pathExtension.lowercased() })
        let isWindowsScheme = extensions.isSubset(of: ["cur", "ani", "inf"]) && extensions.contains("inf")
        if isWindowsScheme {
            do {
                let destination = uniqueDestination(stem: folder.lastPathComponent)
                let warnings = try convertWindowsCape(at: folder.path, infPath: nil, to: destination.path).warnings
                normalizeIdentifier(at: destination)
                reload()
                selectedCapeID = capes.first(where: { $0.fileURL == destination })?.id
                if !warnings.isEmpty {
                    alertMessage = warnings.joined(separator: "\n")
                }
            } catch {
                alertMessage = error.localizedDescription
            }
            return
        }
        var knownHashes = libraryContentHashes()
        var importedCount = 0
        var duplicateCount = 0
        var failures: [String] = []
        var importWarnings: [String] = []
        var firstImported: URL?
        for candidate in candidates {
            do {
                let result = try importOne(candidate)
                importWarnings.append(contentsOf: result.warnings.map { "\(candidate.lastPathComponent): \($0)" })
                if removeIfDuplicate(destination: result.destination, knownHashes: knownHashes) != nil {
                    duplicateCount += 1
                    continue
                }
                if let imported = CursorLibrary.load(url: result.destination) {
                    knownHashes.insert(CursorLibrary.contentHash(of: imported))
                }
                importedCount += 1
                if firstImported == nil { firstImported = result.destination }
            } catch {
                failures.append("\(candidate.lastPathComponent): \(error.localizedDescription)")
            }
        }
        reload()
        selectedCapeID = firstImported.flatMap { destination in capes.first(where: { $0.fileURL == destination })?.id }
        var lines: [String] = []
        lines.append("Imported \(importedCount) cursor\(importedCount == 1 ? "" : "s").")
        if duplicateCount > 0 {
            lines.append("Skipped \(duplicateCount) duplicate\(duplicateCount == 1 ? "" : "s") (identical cursors already in library).")
        }
        if !failures.isEmpty {
            lines.append("Skipped \(failures.count) file\(failures.count == 1 ? "" : "s"):")
            lines.append(contentsOf: failures.prefix(8).map { "• \($0)" })
            if failures.count > 8 { lines.append("• …and \(failures.count - 8) more") }
        }
        lines.append(contentsOf: importWarnings.prefix(8))
        alertMessage = lines.joined(separator: "\n")
    }

    private func normalizeIdentifier(at destination: URL) {
        if var imported = CursorLibrary.load(url: destination) {
            let destinationStem = (destination.lastPathComponent as NSString).deletingPathExtension
            if imported.identifier != destinationStem {
                imported.identifier = destinationStem
                try? CursorLibrary.save(imported, to: destination)
            }
        }
    }

    private func importOne(_ url: URL) throws -> (destination: URL, warnings: [String]) {
        let ext = url.pathExtension.lowercased()
        let stem = (url.lastPathComponent as NSString).deletingPathExtension
        let imageExtensions = ["svg", "png", "jpg", "jpeg", "gif", "tiff", "tif", "heic", "webp", "bmp"]
        let destinationStem: String
        if ext == "cape" {
            destinationStem = libraryStem(for: url, fallback: stem)
        } else if imageExtensions.contains(ext) {
            destinationStem = "local.mousecape." + sanitizedIdentifierStem(stem)
        } else {
            destinationStem = stem
        }
        let destination = uniqueDestination(stem: destinationStem)
        var importWarnings: [String] = []
        switch ext {
        case "cape":
            try FileManager.default.copyItem(at: url, to: destination)
        case "cursor":
            importWarnings = try convertMacursorCape(at: url.path, to: destination.path).warnings
        case "cur", "ani":
            importWarnings = try convertWindowsCape(at: url.path, infPath: nil, to: destination.path).warnings
        case "inf":
            importWarnings = try convertWindowsCape(at: url.path, infPath: url.path, to: destination.path).warnings
        case "svg", "png", "jpg", "jpeg", "gif", "tiff", "tif", "heic", "webp", "bmp":
            try createCape(fromImageAt: url, identifier: destinationStem, to: destination)
        default:
            throw NSError(domain: "Mousecape", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unsupported file: \(url.lastPathComponent)"])
        }
        normalizeIdentifier(at: destination)
        return (destination, importWarnings)
    }


    private func sanitizedIdentifierStem(_ stem: String) -> String {
        let mapped = stem.lowercased().map { character in
            character.isLetter || character.isNumber || character == "-" || character == "." ? character : "-"
        }
        let trimmed = String(mapped).trimmingCharacters(in: CharacterSet(charactersIn: "-."))
        return trimmed.isEmpty ? "custom-cursor" : trimmed
    }

    private func createCape(fromImageAt url: URL, identifier: String, to destination: URL) throws {
        let data = try Data(contentsOf: url)
        let image: NSImage
        if url.pathExtension.lowercased() == "svg" {
            guard let rendered = PixelImageIO.renderedImage(fromSVGData: data, maxDimension: 1024) else {
                throw NSError(domain: "Mousecape", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not read SVG image."])
            }
            image = rendered
        } else if let loaded = NSImage(data: data) {
            image = loaded
        } else {
            throw NSError(domain: "Mousecape", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not read image."])
        }
        guard let pngData = PixelImageIO.pngData(from: image) else {
            throw NSError(domain: "Mousecape", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not encode image as PNG."])
        }

        var points = image.size
        if points.width > 1024 {
            let scaleFactor = 1024 / points.width
            points = NSSize(width: 1024, height: points.height * scaleFactor)
        }
        if points.width <= 0 || points.height <= 0 {
            points = NSSize(width: 32, height: 32)
        }

        let name = (url.lastPathComponent as NSString).deletingPathExtension
        let cape = Cape(
            name: name,
            identifier: identifier,
            author: "",
            capeVersion: 1,
            hiDPI: false,
            cursors: [CapeCursor(
                identifier: "com.apple.coregraphics.Arrow",
                displayName: "Arrow",
                frameCount: 1,
                frameDuration: 0,
                hotSpotX: 0,
                hotSpotY: 0,
                pointsWide: min(1024, max(1, Int(points.width.rounded()))),
                pointsHigh: min(1024, max(1, Int(points.height.rounded()))),
                representations: [pngData]
            )],
            fileURL: destination
        )
        try CursorLibrary.save(cape, to: destination)
    }

    func revealLibraryInFinder() {
        NSWorkspace.shared.open(DirectoryLocations.capesDirectory)
    }

    /// The login daemon resolves the applied cape as "<Identifier>.cape"
    /// (listen.m), so library files are named by their internal identifier
    /// whenever it is a safe filename.
    private func libraryStem(for url: URL, fallback: String) -> String {
        guard let cape = CursorLibrary.load(url: url) else { return fallback }
        return libraryStem(forIdentifier: cape.identifier, fallback: fallback)
    }

    private func libraryFileName(for url: URL) -> String {
        let stem = (url.lastPathComponent as NSString).deletingPathExtension
        return libraryStem(for: url, fallback: stem) + ".cape"
    }

    private func libraryStem(forIdentifier identifier: String, fallback: String) -> String {
        let candidate = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty, !candidate.contains("/"), !candidate.contains(":") else {
            return fallback
        }
        return candidate
    }

    private func uniqueDestination(stem: String) -> URL {
        let directory = DirectoryLocations.capesDirectory
        var candidate = directory.appendingPathComponent(stem + ".cape")
        var counter = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(stem) \(counter).cape")
            counter += 1
        }
        return candidate
    }
}
