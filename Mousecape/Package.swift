// swift-tools-version: 6.2
import PackageDescription

// Full Swift Package Manager build. The Xcode project this package replaced
// had five targets: the Mousecape app, the MousecapeHelper login item, two
// QuickLook app extensions, and the mousecloak CLI tool. SPM has no app or
// app-extension product types, so every bundle member is an executable
// target and scripts/release-build.sh assembles the .app/.appex bundles by
// hand (including signing the extensions with their own entitlements before
// the main app).
//
// The cursor engine is mid-port from Objective-C to Swift. MousecapeEngine
// is the Swift target (implementations exported with @_cdecl under their
// original C names); MousecapeEngineC is the clang target holding the
// not-yet-ported .m files plus the public headers that remain the API
// contract, and Globals.m for the C variables Swift cannot define.
// MousecapeCGS is a header-only shim exposing the private CGS headers and
// the NSCursor private category to Swift. MousecapeEngine re-exports
// MousecapeEngineC, so existing importers are unchanged.

let argumentParser = "https://github.com/apple/swift-argument-parser"

let package = Package(
    name: "Mousecape",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Mousecape", targets: ["Mousecape"]),
        .executable(name: "MousecapeHelper", targets: ["MousecapeHelper"]),
        .executable(name: "MousecapeQuickLook", targets: ["MousecapeQuickLook"]),
        .executable(name: "MousecapeQuickLookThumbnail", targets: ["MousecapeQuickLookThumbnail"]),
        .executable(name: "mousecloak", targets: ["MousecloakCLI"]),
    ],
    dependencies: [
        .package(url: argumentParser, from: "1.2.0"),
    ],
    targets: [
        // Remaining Objective-C engine files (sources shrink as the port
        // proceeds) plus the shared headers. Path is mousecloak/; the
        // Swift files there (CursorImport.swift) are not in sources.
        .target(
            name: "MousecapeEngineC",
            dependencies: ["MousecapeCGS"],
            path: "mousecloak",
            exclude: [
                "analyze_cursor_aliases.m",
                "discover_cursors.m",
                "CursorImport.swift",
            ],
            sources: [
                "Globals.m",
                "MCLoggerC.m",
                "CursorCompositing.m",
                "NativeCursorBridge.m",
                "AdaptiveCursorIPC/AdaptiveCursorIPC.m",
            ],
            publicHeadersPath: ".",
            cSettings: [
                .headerSearchPath("."),
                .headerSearchPath("CGSInternal"),
            ],
            linkerSettings: [
                .linkedFramework("Cocoa"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("SystemConfiguration"),
                .linkedFramework("Security"),
            ]
        ),
        // Header-only shim for the private headers Swift needs.
        .target(
            name: "MousecapeCGS",
            path: "CGSShim",
            publicHeadersPath: ".",
            cSettings: [
                .headerSearchPath("../mousecloak"),
                .headerSearchPath("../mousecloak/CGSInternal"),
            ]
        ),
        // Swift cursor engine (MousecapeEngine/*.swift).
        .target(
            name: "MousecapeEngine",
            dependencies: ["MousecapeEngineC", "MousecapeCGS"],
            path: "MousecapeEngine",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "Mousecape",
            dependencies: ["MousecapeEngine"],
            path: "Mousecape",
            exclude: [
                "Assets.xcassets",
                "Mousecape-Info.plist",
                "DefaultMacCape.cape",
            ],
            sources: ["SwiftUI", "Shared/CursorImport.swift"],
            resources: [.process("Localizable.xcstrings")],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .executableTarget(
            name: "MousecapeHelper",
            dependencies: ["MousecapeEngine"],
            path: "MousecapeHelper",
            exclude: [
                "MousecapeHelper-Info.plist",
            ],
            sources: [
                "HelperDebugLog.swift",
                "MenuBarContentView.swift",
                "MousecapeHelperApp.swift",
                "Shared/DebugLogger.swift",
            ],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "MousecapeQuickLook",
            path: "MousecapeQuickLook",
            exclude: [
                "Info.plist",
                "MousecapeQuickLook.entitlements",
                "de.lproj", "en.lproj", "fr.lproj", "ja.lproj", "ko.lproj",
                "zh-Hans.lproj", "zh-Hant.lproj",
            ],
            sources: [
                "PreviewProvider.swift",
                "main.swift",
                "Shared/CursorImport.swift",
                "Shared/WindowsCursorParser.swift",
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .executableTarget(
            name: "MousecapeQuickLookThumbnail",
            path: "MousecapeQuickLookThumbnail",
            exclude: [
                "Info.plist",
                "MousecapeQuickLookThumbnail.entitlements",
                "de.lproj", "en.lproj", "fr.lproj", "ja.lproj", "ko.lproj",
                "zh-Hans.lproj", "zh-Hant.lproj",
            ],
            sources: [
                "ThumbnailProvider.swift",
                "main.swift",
                "Shared/CursorImport.swift",
                "Shared/WindowsCursorParser.swift",
            ],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .executableTarget(
            name: "MousecloakCLI",
            dependencies: [
                "MousecapeEngine",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            path: "MousecloakCLI",
            sources: ["main.swift", "Shared/CursorImport.swift"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "MousecapeEngineTests",
            dependencies: ["MousecapeEngine"],
            path: "Tests/MousecapeEngineTests",
            sources: [
                "MCPrefsTests.swift",
                "ScaleTests.swift",
                "BackupNamingTests.swift",
                "MCLoggerTests.swift",
                "CursorImportTests.swift",
                "WindowsCursorParserTests.swift",
                "RepresentationDecodingTests.swift",
                "Shared/CursorImport.swift",
                "Shared/WindowsCursorParser.swift",
            ],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
