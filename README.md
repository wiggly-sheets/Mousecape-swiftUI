<div align="center">

<div style="width: 160px;">
  <img src="Screenshot/Icon-Light.png#gh-light-mode-only" width="160" alt="Mousecape app icon">
  <img src="Screenshot/Icon-Dark.png#gh-dark-mode-only" width="160" alt="Mousecape app icon">
</div>

# Mousecape

<p><b>Replace every pointer on your Mac.</b></p>

<p>
  A free macOS cursor manager rebuilt natively in SwiftUI.<br/>
  Apply themes, convert Windows cursor sets, and design your own.
</p>

<p>
  <a href="https://github.com/wiggly-sheets/Mousecape-swiftUI/releases"><img src="https://img.shields.io/github/downloads/wiggly-sheets/Mousecape-swiftUI/total" alt="GitHub downloads"></a>
  <a href="https://github.com/wiggly-sheets/Mousecape-swiftUI/releases"><img src="https://img.shields.io/github/v/release/wiggly-sheets/Mousecape-swiftUI" alt="Latest release"></a>
  <a href="https://github.com/wiggly-sheets/Mousecape-swiftUI/issues"><img src="https://img.shields.io/github/issues/wiggly-sheets/Mousecape-swiftUI" alt="GitHub issues"></a>
  <a href="https://github.com/wiggly-sheets/Mousecape-swiftUI/stargazers"><img src="https://img.shields.io/github/stars/wiggly-sheets/Mousecape-swiftUI" alt="GitHub stars"></a>
</p>

<p>
  <a href="https://github.com/wiggly-sheets/Mousecape-swiftUI/releases/latest"><b>Download</b></a>
  &nbsp;·&nbsp;
  <a href="#installation">Install guide</a>
  &nbsp;·&nbsp;
  <a href="#build-from-source">Build from source</a>
  &nbsp;·&nbsp;
  <a href="#license">License</a>
</p>

<img src="Screenshot/Home_lg.png#gh-light-mode-only" width="720" alt="Mousecape main window">
<img src="Screenshot/Home_dk.png#gh-dark-mode-only" width="720" alt="Mousecape main window">

</div>

---

A Mac cursor is a set of slightly different pointers for every job: arrow, text caret, resize handles, spinner, and dozens more. Mousecape swaps the whole set at once, so the cursor stays consistent everywhere macOS asks for one.

This repository is the **wiggly-sheets fork**. It rebuilds the app natively in SwiftUI, drops the private `Mousecape-Core` submodule, and keeps the original `mousecloak` cursor engine. It is compatible with macOS 27 and macOS 14 or later, and it converts Windows cursor sets in one click.

> **Note:** Cursor theming relies on private CoreGraphics APIs. A macOS update can change that behaviour until Mousecape is updated to match.

---

## Features

### Themes and applying

- Static and animated system cursors
- Cursor theme library with live previews
- Reset to the system cursor from the menu or with **⌘R**
- Dump the cursors currently in use
- Modern and Classic display modes: edit 15 grouped cursor types or all 52 macOS types individually
- Cursor scale from 0.5× to 4×, animated/static per-theme toggle, and left-hand mirroring
- Menu bar helper with quick open and reset

### Separate light and dark cursors

Enable **Separate Light & Dark Cursors** in Settings or from the menu bar helper, then pick a theme for each appearance. Applied cursors switch automatically when macOS changes appearance.

Preference keys in the `com.sdmj76.Mousecape` domain: `MCAppearanceCursorsEnabled`, `MCLightCursor`, `MCDarkCursor`. An empty or disabled key falls back to the normally applied cursor.

### Import and conversion

- `.cape` files, MaCursor `.cursor` themes, and Windows `.cur` / `.ani` files
- Windows `.inf` schemes and folders of cursor files, including batch folder import with skip reasons and content deduplication
- SVG and raster images (PNG, JPG, GIF, TIFF, HEIC, WebP, BMP) as single-cursor themes
- Drag and drop onto the window
- `mousecloak import <path> [-o output.cape] [--inf-path scheme.inf]` in the terminal

Windows animated cursors keep their per-frame pacing by resampling onto a shared tick, capped at the 24-frame cape limit.

### Cursor editor

- Drag the hotspot directly in the editor preview, or fine-tune with sliders and one-click centring
- Animated previews in place
- Add a cursor from an image or SVG, or draw one from scratch in the pixel editor (16–64 px canvas, pencil, eraser, fill, eyedropper, hotspot tool, undo)
- Edit existing cursors pixel by pixel

### Bundled themes and Store

Three sample themes ship in the app and are copied into your library on first launch: MacOS 26, Unity2016Blue, and BigHero6. Existing themes are never overwritten. The full collection lives in [mousecape-themes](https://github.com/wiggly-sheets/mousecape-themes) and installs from the in-app **Store**. See [THIRD_PARTY_THEMES.md](THIRD_PARTY_THEMES.md) for provenance.

### More

- Quick Look preview and Finder thumbnails for `.cape` files
- Launch at Login helper
- English UI strings in this rebuild

---

## Download

<div align="center">

<a href="https://github.com/wiggly-sheets/Mousecape-swiftUI/releases/latest"><img src="https://img.shields.io/badge/download-Mousecape-2EA043?style=flat&logo=apple&logoColor=white" alt="Download Mousecape"></a>

</div>

---

## Installation

There are two ways to install Mousecape: with Homebrew if you live in the terminal, or by downloading the DMG directly. Both install the same app.

### Install with Homebrew

```bash
brew install --cask wiggly-sheets/tap/mousecape
```

This taps the repository and installs Mousecape in one step.

### Install manually

#### Step 1: Download

Pick the DMG for your Mac from the [latest release](https://github.com/wiggly-sheets/Mousecape-swiftUI/releases/latest):

- `Mousecape-<version>-arm64.dmg` for Apple Silicon
- `Mousecape-<version>-x86_64.dmg` for Intel

#### Step 2: Verify your download (optional)

Each release includes a `checksums.txt`. Download both the DMG and `checksums.txt` into the same folder, then in Terminal:

```bash
cd ~/Downloads
shasum -a 256 -c checksums.txt
```

A result ending in `OK` means the file matches the published release.

#### Step 3: Install

Open the DMG and drag Mousecape to your Applications folder.

#### Step 4: Open Mousecape

Release builds are ad-hoc signed, not notarized. If macOS blocks the first launch, right-click Mousecape and choose **Open**.

#### Step 5: Choose a theme

Open Mousecape, select a theme, and click **Apply**. To change cursors later, use the menu bar helper or open the app again.

---

## Updating

Mousecape is not on the Mac App Store, so it does not update itself automatically.

### Updating with Homebrew

```bash
brew upgrade --cask mousecape
```

Your themes, settings, and preferences are kept.

### Updating a manual download

Download the latest DMG from the [releases page](https://github.com/wiggly-sheets/Mousecape-swiftUI/releases/latest), open it, and drag Mousecape into Applications. Choose **Replace** when asked. Themes and preferences live separately from the app, so they are not touched.

---

## Getting started

<details>
<summary>Set up Launch at Login</summary>

1. Open Mousecape
2. Go to **Settings > General** and enable **Launch at Login**

Mousecape then starts in the background at login and shows a menu bar icon you can use to open the app or reset the system cursor.

> **Note:** The helper always runs in the background for session monitoring. The **Show Menu Bar Tool** toggle only controls whether the menu bar icon is visible.

</details>

<details>
<summary>Create custom cursor sets or import Windows cursors</summary>

- Import from Windows:
  1. Extract the downloaded cursor package
  2. Click **+** and choose **Import Windows Cursors**
  3. Select the folder containing the cursor files

  If the folder contains an `.inf` file, Mousecape parses it to map cursor files to the correct cursor types. Otherwise it uses filename matching.

- Create from scratch:
  1. Click **+** to add a cursor set
  2. Click **+** to add pointers
  3. Drag and drop image or cursor files into the edit window
  4. Drag the hotspot in the preview or use the sliders, then adjust other parameters
  5. Save and apply the theme

**Modern / Classic mode**

Switch with **Settings > Appearance > Display Mode**:

- **Modern Mode**: 15 Windows cursor groups. Editing one cursor applies the change to all related macOS cursor types in the same group.
- **Classic Mode**: edit each of the 52 macOS cursor types individually.

</details>

<details>
<summary>Import or export .cape files</summary>

- Click **Import** and select a `.cape` file in the Finder window
- Or drag and drop `.cape` files onto the app window
- Or double-click a `.cape` file in Finder
- Click **Export** and choose where to save the `.cape` file

`.cape` is Mousecape's cursor format: one file holds a complete cursor set.

> **Note:** Cape files saved with v1.1.0+ use HEIF images and may not open in older Mousecape versions. Existing cape files are upgraded automatically when saved.

</details>

<details>
<summary>Reset the system cursor</summary>

- Choose **File > Reset System Cursor** from the menu bar
- Or press **⌘R**

</details>

<details>
<summary>Dump the current cursor</summary>

Choose **File > Dump Current Cursor** from the menu bar.

</details>

---

## Build from source

Prefer to build Mousecape yourself? Here is how.

### Prerequisites

- macOS 14 or later
- **Xcode 26** or a Swift 6.2 toolchain (the package uses `swift-tools-version: 6.2`)
- [create-dmg](https://github.com/create-dmg/create-dmg) to build DMGs: `brew install create-dmg`

### Step 1: Clone the repo

```bash
git clone https://github.com/wiggly-sheets/Mousecape-swiftUI.git
cd Mousecape-swiftUI
```

No submodule step is needed.

### Step 2: Build and test

```bash
make test
```

This builds all five products with SwiftPM: the Mousecape app, MousecapeHelper login helper, both Quick Look extensions, and the `mousecloak` CLI.

### Step 3: Assemble release artifacts (optional)

```bash
make release-artifacts
make verify
```

This builds per-architecture DMGs and checksums into `release/`, then verifies them. `make install` installs the assembled app into `/Applications` (override with `INSTALL_DIR=...`).

The package lives in `Mousecape/Package.swift`. SwiftPM has no app or app-extension product types, so the app, helper, and extensions are executable targets over the shared `MousecapeEngine` library, and `scripts/release-build.sh` assembles the signed bundles by hand. Open `Mousecape/Package.swift` in Xcode to work on the code.

### What the rebuilt editor covers

The SwiftUI editor covers applying and resetting themes, importing and converting cursor formats, editing cursor hotspots and sizes, per-appearance light/dark themes, cursor scale, and left/right handedness. It includes drag-to-place hotspot editing, animated previews, an add-cursor sheet, English localization strings, and the upstream app icon. It does not reproduce every feature of the original app.

---

## Requirements

- macOS Sonoma (14) or later
- Separate builds for Apple Silicon and Intel Macs
- Xcode 26 or Swift 6.2 toolchain, and `create-dmg` for building from source

---

## Example cursors

Example cursors live in the [Example](Example/) directory:

- **Kiriko.cape**: by [ArakiCC](https://space.bilibili.com/14913641), licensed under CC BY-NC-ND 4.0 (Attribution-NonCommercial-NoDerivs 4.0)
- **Default_macOS 15.cape**: default cursors extracted from macOS 15
- **Default_macOS 26.cape**: default cursors extracted from macOS 26
- [Windows](Example/Windows/): Windows versions of sample cursors

The "Kiriko" theme shown in the screenshots is also by ArakiCC.

---

## Troubleshooting

If you run into trouble, check the fixes below first. For more help, [open an Issue](https://github.com/wiggly-sheets/Mousecape-swiftUI/issues).

> **macOS system limits:**
>
> - **Image size**: max import size is **512×512 px**. Images are scaled to **64×64 px** at 1×. Larger images are scaled down; smaller images are scaled up and may look softer.
> - **Animation frames**: max **24 frames** per animated cursor. Extra frames are downsampled while preserving animation timing.

<details>
<summary>Custom cursor only applies in Mousecape or the Dock</summary>

**Symptoms:** The cursor changes inside Mousecape or the Dock, then reverts elsewhere.

**Cause:** Non-default pointer colours in macOS Accessibility settings can stop Mousecape from applying cursors globally.

**Solution:**

1. Open **System Settings > Accessibility > Display**
2. Find **Pointer** and click **Reset Color**
3. Re-apply the theme in Mousecape

The pointer must use the default colour scheme (white outline, black fill).

</details>

<details>
<summary>Cursor does not apply in some apps</summary>

**Symptoms:** The cursor does not change inside certain windows, such as Terminal or Excel.

**Cause:** Some apps draw their own cursors and override the system cursor.

**Solution:** There is no safe workaround. This affects only certain apps.

</details>

**MacBook Neo:** Custom pointers may misbehave on this model due to macOS power-saving policy. No fix is planned without test hardware; an official Apple update is awaited. [Related discussion](https://www.reddit.com/r/macbook/comments/1rvde0d/strange_laggy_cursor_issue_with_neo/).

---

## Privacy

Mousecape runs on your Mac. Themes, preferences, and cursor settings stay local. The app has no telemetry and does not collect usage data. The in-app Store downloads themes from the mousecape-themes repository when you choose to browse or install them.

---

## Security

Mousecape changes system cursors using private CoreGraphics APIs, so some behaviour depends on macOS internals Apple does not document or promise. A few things worth knowing:

- **Private API use**: Cursor application goes through `CGS` / CoreGraphics calls. A macOS update may break or change them.
- **Local state only**: Theme files are data. The app does not run downloaded code.
- **Reset any time**: Choose **File > Reset System Cursor** or press **⌘R** to restore the system cursor.
- **Ad-hoc signed releases**: Release builds are signed ad-hoc and not notarized; they do not carry an Apple Developer ID.
- **No trademark or redistribution permission**: The license restricts redistribution of the SwiftUI code. See below.

Found a security problem? Open an issue or contact the maintainers privately if the report includes sensitive details.

---

## License

This project uses a **dual-section license**:

- Alex Zielenski's original code (Objective-C model layer and private API layer) remains under its original BSD-like terms.
- The SwiftUI interface, CLI rewrite, Windows cursor conversion, and documentation by sdmj76 are covered by the Mousecape Non-Commercial License, which prohibits redistribution and requires attribution.

The compiled application includes both sections, so using or distributing the Software as a whole must comply with the stricter terms. See [LICENSE](LICENSE) for full details.

---

## Acknowledgments

- Original Mousecape by [Alex Zielenski](https://github.com/alexzielenski)
- "Kiriko" example cursor by [ArakiCC](https://space.bilibili.com/14913641)
- UI guidance by [Winter喵](https://space.bilibili.com/15016945)
- SwiftUI redesign and Liquid Glass adaptation by [sdmj76](https://space.bilibili.com/224661756)
- SwiftUI code and localization assistance by [Claude Code](https://claude.ai/code)
- SwiftUI rebuild and fork maintained under [wiggly-sheets](https://github.com/wiggly-sheets)

---

## Support

Mousecape is free. The upstream UI remake author accepts support on [Ko-fi](https://ko-fi.com/sdmj76). For fork bugs, feature requests, and questions, open an [Issue](https://github.com/wiggly-sheets/Mousecape-swiftUI/issues).
