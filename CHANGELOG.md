# Changelog

## [1.3.1] - 2026-12-31

- Fixed a crash when applying capes with `Data` cursor representations by checking Core Foundation types before treating a representation as a `CGImage`.
- Release builds now record the real SDK version while keeping macOS 14.0 as the minimum, restoring macOS 27 Liquid Glass window controls.
- Added a Home warning when macOS custom pointer colour is enabled, since it overrides cape artwork in normal apps and can make cursors appear only over the Dock. The warning links to Accessibility > Display settings.

## [1.3.0] - 2026-12-21

- Full Swift Package Manager build: the Xcode project is gone. `make test` builds the app, helper, both QuickLook extensions, and the `mousecloak` CLI from `Mousecape/Package.swift`; releases assemble the signed bundles in `scripts/release-build.sh`.
- Ported the mousecloak engine from Objective-C to Swift behind the same C API (@_cdecl exports; Globals.m and MCLoggerC.m remain in C). Added a 27-test suite covering preferences, scale clamping, backup naming, the logger, and .cur/.ani import.
- Brought in upstream v1.3 fixes: hide the pointer while applying or resetting cursors to reduce flicker; verify restored cursors before removing their backups and abort a fresh apply if any backup fails; rebuild cursor backups on the first helper start of a login session; repair the stale login item after app updates; clamp hotspots to the actual cursor size.
- Cursor scale now only uses CoreGraphics and no longer writes the `com.apple.universalaccess` cursor size preference.
- Quick Look and Finder thumbnails now accept Microsoft `.cur` and `.ani` files.
- Corrected Windows cursor role mapping: `Busy`/`Wait` maps to the macOS spinning wait cursor, and `AppStarting`/`Working in Background` maps to the busy cursor.
- Added optional cursor shadows in Settings > Advanced, composited during apply and off by default.
- Added MacBook Neo canvas padding: pads small theme cursors to a 96x96 canvas while preserving the hotspot, enabled by default on MacBook Neo and configurable in Settings > Advanced.
- Added adaptive native registration for full-frame cursor animations up to 512 frames, with a 24-frame compatibility fallback that preserves animation duration, session-scoped archival backups, restore verification, and helper capability prewarming.
- Raised the import limit to 1024 pixels (up from 512); .cape creation and dumps now write binary plists, and the editor and Add Cursor sheet support up to 1024-point sizes and 512 frames.
- Added background editor saves with a Saving… indicator and aligned hotspot previews for non-square cursors.
- Added a Switch Cursor picker to the menu bar helper, including fresh/reapply handling, appearance slot updates, and IPC prewarming.
- Opening a .cape file from Finder now brings the main window to the front.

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
