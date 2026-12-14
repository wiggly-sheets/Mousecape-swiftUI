// swift-tools-version: 6.2
import PackageDescription

// Full Swift Package Manager build. The Xcode project this package replaced
// had five targets: the Mousecape app, the MousecapeHelper login item, two
// QuickLook app extensions, and the mousecloak CLI tool. SPM has no app or
// app-extension product types, so every bundle member is an executable
// target and scripts/release-build.sh assembles the .app/.appex bundles by
// hand (including signing the extensions with their own entitlements before
// the main app).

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
        // The ObjC cursor engine (mousecloak/*.m) as a plain library target.
        // Every Swift target imports it instead of using a bridging header.
        .target(
            name: "MousecapeEngine",
            path: "mousecloak",
            exclude: [
                "main.swift",
                "CursorImport.swift",
                "analyze_cursor_aliases.m",
                "discover_cursors.m",
                "mousecloak-Bridging-Header.h",
                "mousecloak-Prefix.pch",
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
        .executableTarget(
            name: "Mousecape",
            dependencies: ["MousecapeEngine"],
            path: "Mousecape",
            exclude: [
                "Assets.xcassets",
                "Mousecape-Bridging-Header.h",
                "Mousecape-Info.plist",
                "Mousecape-Prefix.pch",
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
                "HelperBridge.h",
                "HelperBridge.m",
                "MousecapeHelper-Info.plist",
                "MousecapeHelper-Bridging-Header.h",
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
    ]
)