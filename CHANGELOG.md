# Changelog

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
