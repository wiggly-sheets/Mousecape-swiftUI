# Changelog

## [Unreleased]

- Full Swift Package Manager build: the Xcode project is gone. `make test` builds the app, helper, both QuickLook extensions, and the `mousecloak` CLI from `Mousecape/Package.swift`; releases assemble the signed bundles in `scripts/release-build.sh`.
- Ported the mousecloak engine from Objective-C to Swift behind the same C API (@_cdecl exports; Globals.m and MCLoggerC.m remain in C). Added a 25-test suite covering preferences, scale clamping, backup naming, the logger, and .cur/.ani import.

## [1.2.1] - 2026-12-13

- Batch folder import: import every cursor in a folder, skip unimportable files with reasons, and dedupe identical cursors by content (edited variants kept distinct).
- Light/Dark cursors are now assigned with slot cards in the main window (live previews, Use Selected / Clear), replacing the long dropdown pickers; applying a cape also saves it to the slot for the current appearance.
- Cursor scale can now go down to 0.1x.
- Fixed sidebar Import/Reload toolbar buttons overflowing into the >> menu.
- Windows .ani import preserves per-frame pacing by resampling frames onto a shared tick (capped at the 24-frame cape limit).
- Bundled themes gain a provenance/license record in THIRD_PARTY_THEMES.md (redistribution rights unverified, as noted there).

## [1.2.0] - 2026-12-13

First wiggly-sheets fork release. The main app is now rebuilt natively in this repository (the private Mousecape-Core submodule is gone), so the app builds from a plain clone.

- Per-appearance themes: separate light and dark cursor sets, picked in the main window or Settings, previewed live with a System/Light/Dark preview switch, applied automatically when macOS switches appearance.
- All 46 bundled themes ship inside the app and are seeded into the library on first launch.
- Import in-app: `.cape` files, MaCursor `.cursor` themes, Windows `.cur`/`.ani` files, `.inf` schemes and folders of them, plus SVG and raster images as single-cursor themes. Drag and drop onto the window works too.
- From-scratch cursor editor: add cursors by importing an image/SVG or drawing pixel by pixel (16-64px canvas, pencil, eraser, fill, eyedropper, hotspot tool, undo). Edit existing cursors pixel by pixel.
- Drag the hotspot directly in the editor preview; animated cursors preview in place.
- Cursor scale now reaches 0.25x (the engine clamp previously refused anything below 1.0).
- `mousecloak import` CLI converts MaCursor and Windows cursor sets from the terminal.
- Upstream Mousecape app icon and English localization strings included.
