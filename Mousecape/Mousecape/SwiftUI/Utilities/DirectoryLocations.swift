import Foundation

enum DirectoryLocations {
    static var applicationSupportDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
    }

    static var capesDirectory: URL {
        applicationSupportDirectory.appendingPathComponent("Mousecape/capes", isDirectory: true)
    }

    static var bundledThemesDirectory: URL? {
        Bundle.main.resourceURL?.appendingPathComponent("BundledThemes", isDirectory: true)
    }

    static func ensureCapesDirectory() {
        try? FileManager.default.createDirectory(at: capesDirectory, withIntermediateDirectories: true)
    }
}
