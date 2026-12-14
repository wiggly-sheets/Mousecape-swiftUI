<div align="center">

<div style="width: 160px;">
  <!-- Light mode -->
  <img src="Screenshot/Icon-Light.png#gh-light-mode-only" width="160">
  <!-- Dark mode -->
  <img src="Screenshot/Icon-Dark.png#gh-dark-mode-only" width="160">
</div>

# Mousecape-swiftUI

<p>
  <!-- GitHub Downloads -->
  <a href="https://github.com/sdmj76/Mousecape-swiftUI/releases">
    <img src="https://img.shields.io/github/downloads/sdmj76/Mousecape-swiftUI/total" alt="GitHub all releases">
  </a>
  <!-- GitHub Release Version -->
  <a href="https://github.com/sdmj76/Mousecape-swiftUI/releases">
    <img src="https://img.shields.io/github/v/release/sdmj76/Mousecape-swiftUI" alt="GitHub release (with filter)">
  </a>
  <!-- GitHub Issues -->
  <a href="https://github.com/sdmj76/Mousecape-swiftUI/issues">
    <img src="https://img.shields.io/github/issues/sdmj76/Mousecape-swiftUI" alt="GitHub issues">
  </a>
  <!-- GitHub Stars -->
  <a href="https://github.com/sdmj76/Mousecape-swiftUI/stargazers">
    <img src="https://img.shields.io/github/stars/sdmj76/Mousecape-swiftUI" alt="GitHub Repo stars">
  </a>
</p>

A free macOS cursor manager that allows you to easily replace Mac system pointers.
<br/>
**Compatible with macOS 27, featuring a fully liquid glass design. Supports one-click conversion from Windows cursor.**
<br/>
English | [中文](README_zh.md)
</div>

---

## Interface Display

<div align="center" style="display: flex; gap: 20px; justify-content: center; align-items: flex-start;">
  <img src="Screenshot/Home_lg.png#gh-light-mode-only" width="48%" style="height: auto;" />
  <img src="Screenshot/Edit_lg.png#gh-light-mode-only" width="48%" style="height: auto;" />
  <img src="Screenshot/Home_dk.png#gh-dark-mode-only" width="48%" style="height: auto;" />
  <img src="Screenshot/Edit_dk.png#gh-dark-mode-only" width="48%" style="height: auto;" />
</div>

> The cursor theme "Kiriko" shown in the screenshots is created by [ArakiCC](https://space.bilibili.com/14913641), available in the example files.

## Features

- Customize Mac system cursors, supporting both static and animated cursors
- One-click conversion of Windows cursor formats (.cur / .ani), mapping 85% of macOS cursor types
- Intuitive hotspot editing — drag the hotspot directly in the preview, or fine-tune with sliders and one-click centering
- Animated/static cursor toggle — switch each theme between animated and static cursors, applied system-wide
- Quickly preview Windows format pointers and support quick preview for macOS.
- Left-hand mode: mirror cursors horizontally for left-handed users
- Multi-language support: English, Simplified Chinese, Traditional Chinese, Japanese, Korean, German, French (original app; this rebuild currently ships English strings)
- Separate light and dark cursors (fork addition): enable **Separate Light & Dark Cursors** in Settings (or in the menu-bar helper menu) and pick a theme for each appearance; the applied cursor switches automatically when macOS switches appearance. Preference keys: `MCLightCursor`, `MCDarkCursor`, `MCAppearanceCursorsEnabled` in the `com.sdmj76.Mousecape` preferences domain (empty or disabled falls back to the normally applied cursor)
- Bundled themes (fork addition): the app ships three sample themes copied into your library on first launch (existing themes are never overwritten). The full collection lives in the [mousecape-themes](https://github.com/wiggly-sheets/mousecape-themes) repository and installs from the in-app **Store**; see [THIRD_PARTY_THEMES.md](THIRD_PARTY_THEMES.md) for provenance pointers
- Import other cursor formats (fork addition): the in-app Import button and drag-and-drop accept `.cape` files, MaCursor `.cursor` themes, and Windows `.cur`/`.ani` files, `.inf` schemes, and folders of them. SVG and raster images (PNG, JPG, GIF, TIFF, HEIC, WebP, BMP) can be imported as single-cursor themes, and any cursor can be redrawn from scratch in the built-in pixel editor. Light/dark theme pickers live in Settings and the menu-bar helper; applying a cape saves it to the current appearance slot, and cursor scale goes from 0.5x to 4x. The bundled `mousecloak` CLI converts the same inputs from the terminal: `mousecloak import <path> [-o output.cape] [--inf-path scheme.inf]`

## Building from source (this fork)

This fork no longer depends on the private `Mousecape-Core` submodule. The main app is rebuilt natively in this repository under `Mousecape/Mousecape/SwiftUI/`, sharing the original `mousecloak` apply engine from `Mousecape/mousecloak/`. A plain clone builds without any submodule step:

```bash
git clone https://github.com/wiggly-sheets/Mousecape-swiftUI.git
cd Mousecape-swiftUI
make test             # build all five products with SwiftPM
make release-artifacts # assemble per-arch release DMGs
```

The package lives in `Mousecape/Package.swift`. SwiftPM has no app or app-extension product types, so the app, login helper, both QuickLook extensions, and the `mousecloak` CLI are executable targets over the shared `MousecapeEngine` ObjC library, and `scripts/release-build.sh` assembles the signed bundles by hand. Open `Mousecape/Package.swift` in Xcode to work on the code.

The rebuilt editor covers applying and resetting themes, importing and converting cursor formats, editing cursor hotspots and sizes, per-appearance light/dark themes, cursor scale, and left/right handedness. It includes drag-to-place hotspot editing in the editor preview, animated cursor previews, an add-cursor sheet (from an image/SVG or drawn pixel by pixel), English localization strings, and the upstream Mousecape app icon. It does not reproduce every feature of the original private app.

## Download & Installation
### System Requirements

- macOS Sonoma (14) or later
- Support Architectures: separate builds for Intel and Apple Silicon Macs

Install with Homebrew:

```bash
brew install --cask wiggly-sheets/tap/mousecape
```

Or download the latest version from the [Releases](https://github.com/wiggly-sheets/Mousecape-swiftUI/releases) section of this GitHub page.

If you encounter any problems, we recommend that you first check the [Troubleshooting](#troubleshooting) section.

## Example Cursors

Example cursors are located in the [Example](Example/) directory, including the following:

**Kiriko.cape**: Created by [ArakiCC](https://space.bilibili.com/14913641), licensed under CC BY-NC-ND 4.0 (Attribution-NonCommercial-NoDerivs 4.0)

**Default_macOS 15.cape**: Default cursors extracted from macOS 15 system

**Default_macOS 26.cape**: Default cursors extracted from macOS 26 system

[Windows](Example/Windows/): Windows version that stores sample cursors

## Getting Started

<details>
<summary>Set Up Launch at Login</summary>

1. Open the Mousecape app
2. Go to **Settings > General** and enable **Launch at Login**

When enabled, Mousecape starts in the background at login and provides a menu bar icon that you can use to:
- Open the Mousecape app
- Reset to default system cursor

> **Note:** The Helper always runs in the background for session monitoring. The "Show Menu Bar Tool" toggle only controls the menu bar icon visibility.

</details>
<br>
<details>
<summary>Create Custom Cursor Sets/ Import cursor from Windows format</summary>

- Import cursor from Windows format
  Mousecape supports one-click conversion of Windows cursor themes:

  1. Extract the downloaded Windows cursor package
  2. Click the "+" button and select "Import Windows Cursors"
  3. Select the folder containing the cursor files to import

  If the folder contains an `*.inf` file, Mousecape will automatically parse it to map cursor files to the correct cursor types. Otherwise, it will use filename-based matching.

- Create Custom Cursor Sets
  1. Click the "+" button to add a new cursor set
  2. Click the "+" button to add pointers to customize
  3. Drag and drop image or cursor files into the edit window
  4. Drag the hotspot in the preview or fine-tune it with sliders, and adjust other parameters
  5. Save and apply your theme

**Modern / Classic Mode**

Mousecape offers two `display / editing` modes, switchable via Settings > Appearance > Display Mode:

- **Modern Mode**: Displays cursors in 15 Windows cursor groups. Editing one cursor automatically applies changes to all related macOS cursor types in the same group.
- **Classic Mode**: Edit each of the 52 macOS cursor types individually for full control.

</details>
<br>
<details>
<summary>Import/Export .cape Format Cursors (For sharing)</summary>

- Click the "Import" button, then select the **.cape** format cursor file in the Finder window
- Or drag and drop **.cape** files directly onto the app window to import
- Or double-click a **.cape** file in Finder to open it directly in Mousecape
- Click the "Export" button, then choose where to save the **.cape** cursor file

> **.cape** is Mousecape's proprietary cursor format, containing a complete set of cursors in one file
>
> **Note:** Cape files saved with v1.1.0+ use HEIF image format and may not be compatible with older versions of Mousecape. Existing cape files will be automatically upgraded to the new format when saved.

</details>
<br>
<details>
<summary>Reset System Cursor</summary>

If you want to revert to the default macOS cursor, you can:

- Click **macOS menu bar > File > Reset System Cursor**
- Or use the keyboard shortcut **Cmd+R**

</details>
<br>
<details>
<summary>Extract Current Cursor</summary>

If you want to extract the cursors currently in use, you can:

- Click **macOS menu bar > File > Dump Current Cursor**

</details>

### Supported Image Formats

- **Standard image formats**: PNG, JPEG, TIFF, GIF
- **Windows cursor formats**: .cur (static), .ani (animated)

## Troubleshooting

If you encounter issues, please check the common solutions below first. For more help, please [submit an Issue](https://github.com/sdmj76/Mousecape-swiftUI/issues).

> **Due to macOS system limitations, Mousecape has the following restrictions:**
>
> *Image Size Limit*
>
> - Maximum import size: **512×512 pixels** (larger images will be rejected)
> - All cursor images are automatically scaled to **64×64 pixels** at 1x resolution
> - If the imported image is larger than 64×64 (up to 512×512), it will be automatically scaled down
> - If the imported image is smaller than 64×64, it will be scaled up (may result in lower quality)
>
> *Animation Frame Limit*
>
> - Maximum **24 frames** per animated cursor
> - Animated cursors with more than 24 frames will be automatically downsampled
> - The downsampling preserves animation timing by adjusting frame duration
>
> *Example:* A 32-frame GIF animation will be downsampled to 24 frames, and the frame duration will be increased to maintain the original animation speed.

<br>
<details>
<summary>Custom Cursor Only Applied in Mousecape App / Dock Area</summary>

**Symptoms:** The custom cursor only applied in Mousecape app or Dock area, moving out will revert cursor to system default.

**Cause:** macOS system settings for custom pointer colors can prevent Mousecape from successfully applying cursors globally.

**Solution:** Reset the system pointer color to the default setting:

1. Open **System Settings** > **Accessibility** > **Display**
2. Find the **Pointer** section
3. Click the **Reset Color** button
4. Re-apply your cursor theme in Mousecape

The pointer must use the default color scheme (white outline, black fill) for Mousecape to work properly.

</details>
<br>
<details>
<summary>Cursor Not Apply in Some Other Apps</summary>

**Symptoms:** Cursor does not take effect inside certain app windows, such as Terminal or Excel.

**Cause:** Some apps configure their own custom cursors, which override the system cursor settings.

**Solution:** There is currently no safe workaround. This issue only occurs in certain apps and has limited impact.

</details>
<br>

**MacBook Neo specific**

Custom pointers on this model may currently be malfunctioning due to macOS power-saving policies. There are no plans to fix this issue at this time due to a lack of testing devices; we await an official update from Apple. [Related discussions](https://www.reddit.com/r/macbook/comments/1rvde0d/strange_laggy_cursor_issue_with_neo/)

## Donate

If you like my UI remake, you can support me on [Ko-fi](https://ko-fi.com/sdmj76) :)



## Acknowledgments

- Original project created by [Alex Zielenski](https://github.com/alexzielenski)
- Demo and example cursor "Kiriko" created by [ArakiCC](https://space.bilibili.com/14913641)
- UI guidance by [Winter喵](https://space.bilibili.com/15016945)
- SwiftUI interface redesign and Liquid Glass adaptation by [sdmj76](https://space.bilibili.com/224661756)
- SwiftUI code programming and localization assisted by [Claude Code](https://claude.ai/code)

## Feedback & Issues

If you have questions or suggestions, please submit them on [GitHub Issues](https://github.com/sdmj76/Mousecape-swiftUI/issues).

## A Note from the Author

This is just a tool, and I've polished its UI. But what matters most is your cursor content :)

> *English version translated from Chinese by [Claude Code](https://claude.ai/code)*

---

> **License Notice:** This project uses a dual-section license. Alex Zielenski's original code (ObjC model layer, private API layer) remains under its original BSD-like terms. All SwiftUI interface, CLI rewrite, Windows cursor conversion, and documentation by sdmj76 are covered by the Mousecape Non-Commercial License, which prohibits redistribution and requires attribution. Because the compiled application includes both, redistributing the Software as a whole requires compliance with the stricter terms. See [LICENSE](LICENSE) for full details.
