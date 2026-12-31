#!/usr/bin/env bash
# Build per-arch release DMGs and checksums.txt, or verify them.
# Usage: scripts/release-build.sh build|verify|install X.Y.Z
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

MODE="${1:-}"
VERSION="${2:-}"
APP_NAME="Mousecape"
PACKAGE="Mousecape"
RELEASE_DIR="release"
MIN_MACOS_VERSION="14.0"

die() { echo "error: $*" >&2; exit 1; }

[[ -n "$VERSION" ]] || die "usage: scripts/release-build.sh build|verify|install X.Y.Z"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] || die "invalid version: $VERSION"
[[ "$MODE" != build ]] || command -v create-dmg >/dev/null || die "create-dmg not found (brew install create-dmg)"

stamp_version() {
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$1"
  /usr/libexec/PlistBuddy -c "Set :CFBundleVersion 1" "$1"
}

build_one() {
  local arch="$1"
  local want_dmg="${2:-1}"
  local derived="$RELEASE_DIR/build-$arch"
  local products="$derived/Build/Products/Release"
  local app="$products/$APP_NAME.app"
  local dmg="$RELEASE_DIR/$APP_NAME-$VERSION-$arch.dmg"
  local staging="$RELEASE_DIR/staging-$arch"
  local pkg="$ROOT/$PACKAGE"
  local helper="$app/Contents/Library/LoginItems/MousecapeHelper.app"
  local appex_q="$app/Contents/PlugIns/MousecapeQuickLook.appex"
  local appex_t="$app/Contents/PlugIns/MousecapeQuickLookThumbnail.appex"
  local res="$app/Contents/Resources"

  echo "== $arch: swift build =="
  local sdk_version
  sdk_version="$(xcrun --show-sdk-version)"
  # Xcode 27's SwiftPM records the deployment target as the linked SDK in
  # LC_BUILD_VERSION. macOS gates Liquid Glass and other modern controls on
  # that field, so pass the real SDK version to the linker explicitly.
  local sdk_linker_flags=(-Xlinker -platform_version -Xlinker macos -Xlinker "$MIN_MACOS_VERSION" -Xlinker "$sdk_version")
  # Build first: --show-bin-path alone does not compile anything.
  swift build --package-path "$pkg" -c release --arch "$arch" "${sdk_linker_flags[@]}" >/dev/null
  local bin
  bin="$(swift build --package-path "$pkg" -c release --arch "$arch" --show-bin-path)"

  rm -rf "$app"
  mkdir -p "$app/Contents/MacOS" "$res" \
    "$helper/Contents/MacOS" "$helper/Contents/Resources" \
    "$appex_q/Contents/MacOS" "$appex_q/Contents/Resources" \
    "$appex_t/Contents/MacOS" "$appex_t/Contents/Resources"

  cp "$bin/$APP_NAME" "$app/Contents/MacOS/$APP_NAME"
  cp "$bin/mousecloak" "$app/Contents/MacOS/mousecloak"
  cp "$pkg/$APP_NAME/$APP_NAME-Info.plist" "$app/Contents/Info.plist"
  printf 'APPL????' > "$app/Contents/PkgInfo"

  cp "$bin/MousecapeHelper" "$helper/Contents/MacOS/MousecapeHelper"
  cp "$pkg/MousecapeHelper/MousecapeHelper-Info.plist" "$helper/Contents/Info.plist"
  printf 'APPL????' > "$helper/Contents/PkgInfo"

  cp "$bin/MousecapeQuickLook" "$appex_q/Contents/MacOS/MousecapeQuickLook"
  cp "$pkg/MousecapeQuickLook/Info.plist" "$appex_q/Contents/Info.plist"
  cp -R "$pkg"/MousecapeQuickLook/*.lproj "$appex_q/Contents/Resources/"

  cp "$bin/MousecapeQuickLookThumbnail" "$appex_t/Contents/MacOS/MousecapeQuickLookThumbnail"
  cp "$pkg/MousecapeQuickLookThumbnail/Info.plist" "$appex_t/Contents/Info.plist"

  for binary in \
    "$app/Contents/MacOS/$APP_NAME" \
    "$app/Contents/MacOS/mousecloak" \
    "$helper/Contents/MacOS/MousecapeHelper" \
    "$appex_q/Contents/MacOS/MousecapeQuickLook" \
    "$appex_t/Contents/MacOS/MousecapeQuickLookThumbnail"; do
    stamp="$(xcrun vtool -show-build "$binary")"
    built_minos="$(awk '/^[[:space:]]*minos / {print $2; exit}' <<<"$stamp")"
    built_sdk="$(awk '/^[[:space:]]*sdk / {print $2; exit}' <<<"$stamp")"
    [[ "$built_minos" == "$MIN_MACOS_VERSION" ]] || die "$binary records minos $built_minos, expected $MIN_MACOS_VERSION"
    [[ "$built_sdk" == "$sdk_version" ]] || die "$binary records SDK $built_sdk, expected $sdk_version"
  done
  cp -R "$pkg"/MousecapeQuickLookThumbnail/*.lproj "$appex_t/Contents/Resources/"

  # Compiled Localizable.strings from the SwiftPM app resource bundle.
  local spmres="$bin/${APP_NAME}_${APP_NAME}.bundle/Contents/Resources"
  local lproj_dirs=()
  local lproj_tmp=""
  if [[ -d "$spmres" ]]; then
    shopt -s nullglob
    lproj_dirs=("$spmres"/*.lproj)
    shopt -u nullglob
  fi
  if (( ${#lproj_dirs[@]} == 0 )); then
    while IFS= read -r -d '' dir; do
      lproj_dirs+=("$dir")
    done < <(find "$bin" -type d -name '*.lproj' -print0 2>/dev/null)
  fi
  if (( ${#lproj_dirs[@]} == 0 )) && command -v xcrun >/dev/null && xcrun --find xcstringstool >/dev/null 2>&1; then
    local strings_tmp="$RELEASE_DIR/lproj-$arch"
    rm -rf "$strings_tmp"
    mkdir -p "$strings_tmp"
    xcrun xcstringstool compile "$pkg/$APP_NAME/Localizable.xcstrings" --output-directory "$strings_tmp" >/dev/null
    while IFS= read -r -d '' dir; do
      lproj_dirs+=("$dir")
    done < <(find "$strings_tmp" -type d -name '*.lproj' -print0)
    lproj_tmp="$strings_tmp"
  fi
  if (( ${#lproj_dirs[@]} == 0 )); then
    die "no compiled .lproj localizations found for $APP_NAME"
  fi
  cp -R "${lproj_dirs[@]}" "$res/"
  cp -R "${lproj_dirs[@]}" "$helper/Contents/Resources/"
  if [[ -n "$lproj_tmp" ]]; then
    rm -rf "$lproj_tmp"
  fi

  actool "$pkg/$APP_NAME/Assets.xcassets" --compile "$ROOT/$res" \
    --output-partial-info-plist "$ROOT/$res/actool-partial.plist" \
    --platform macosx --minimum-deployment-target "$MIN_MACOS_VERSION" --target-device mac \
    --app-icon AppIcon --include-all-app-icons >/dev/null
  rm -f "$res/actool-partial.plist"
  actool "$pkg/$APP_NAME/Assets.xcassets" --compile "$ROOT/$helper/Contents/Resources" \
    --output-partial-info-plist "$ROOT/$helper/Contents/Resources/actool-partial.plist" \
    --platform macosx --minimum-deployment-target "$MIN_MACOS_VERSION" --target-device mac >/dev/null
  rm -f "$helper/Contents/Resources/actool-partial.plist"

  cp -R "$pkg/BundledThemes" "$res/"
  cp "$pkg/Mousecape/DefaultMacCape.cape" "$res/"

  stamp_version "$app/Contents/Info.plist"
  stamp_version "$helper/Contents/Info.plist"
  stamp_version "$appex_q/Contents/Info.plist"
  stamp_version "$appex_t/Contents/Info.plist"

  # Sign nested bundles first (extensions keep their sandbox entitlements),
  # then the CLI tool, then the main app last.
  codesign --force --sign - --options runtime \
    --entitlements "$pkg/MousecapeQuickLook/MousecapeQuickLook.entitlements" "$appex_q"
  codesign --force --sign - --options runtime \
    --entitlements "$pkg/MousecapeQuickLookThumbnail/MousecapeQuickLookThumbnail.entitlements" "$appex_t"
  codesign --force --sign - --options runtime "$helper"
  codesign --force --sign - --options runtime "$app/Contents/MacOS/mousecloak"
  codesign --force --sign - --options runtime "$app"

  [[ -x "$app/Contents/MacOS/mousecloak" ]] || die "mousecloak missing in $app"
  [[ -x "$app/Contents/MacOS/$APP_NAME" ]] || die "app binary missing in $app"

  [[ "$want_dmg" == 1 ]] || return 0
  echo "== $arch: dmg =="
  rm -rf "$staging" "$dmg"
  mkdir -p "$staging"
  cp -R "$app" "$staging/"
  # --app-drop-link below creates the Applications symlink; pre-creating it aborts create-dmg
  create-dmg --volname "$APP_NAME $VERSION" \
    --window-size 600 400 \
    --icon "$APP_NAME.app" 150 200 \
    --app-drop-link 450 200 \
    --hide-extension "$APP_NAME.app" \
    "$dmg" "$staging" >/dev/null
  rm -rf "$staging"
  echo "built $dmg"
}

build() {
  mkdir -p "$RELEASE_DIR"
  build_one arm64
  build_one x86_64
  (cd "$RELEASE_DIR" && shasum -a 256 "$APP_NAME-$VERSION-arm64.dmg" "$APP_NAME-$VERSION-x86_64.dmg" > checksums.txt)
  echo "wrote $RELEASE_DIR/checksums.txt"
}

verify() {
  (cd "$RELEASE_DIR" && shasum -a 256 -c checksums.txt)
  local arch dmg mount app found_version
  for arch in arm64 x86_64; do
    dmg="$RELEASE_DIR/$APP_NAME-$VERSION-$arch.dmg"
    [[ -s "$dmg" ]] || die "missing or empty: $dmg"
    hdiutil verify "$dmg" >/dev/null 2>&1 || die "hdiutil verify failed: $dmg"
    mount="$(hdiutil attach -nobrowse -readonly -mountpoint "/tmp/mousecape-verify-$arch" "$dmg" >/dev/null && echo "/tmp/mousecape-verify-$arch")"
    app="$mount/$APP_NAME.app"
    [[ -d "$app" ]] || { hdiutil detach "$mount" >/dev/null 2>&1; die "no $APP_NAME.app inside $dmg"; }
    [[ -x "$app/Contents/MacOS/mousecloak" ]] || { hdiutil detach "$mount" >/dev/null 2>&1; die "mousecloak binary missing inside $dmg"; }
    found_version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
    [[ "$found_version" == "$VERSION" ]] || { hdiutil detach "$mount" >/dev/null 2>&1; die "bundle version $found_version != $VERSION in $dmg"; }
    local sig; sig="$(codesign -dvv "$app" 2>&1 || true)"
    [[ "$sig" == *"Signature=adhoc"* ]] || { hdiutil detach "$mount" >/dev/null 2>&1; die "app in $dmg is not ad-hoc signed"; }
    hdiutil detach "$mount" >/dev/null 2>&1
    echo "verified $dmg (version $found_version, ad-hoc signed)"
  done
}

install() {
  local arch
  arch="$(uname -m)"
  build_one "$arch" 0
  local dest="${INSTALL_DIR:-/Applications}"
  mkdir -p "$dest"
  rm -rf "$dest/$APP_NAME.app"
  cp -R "$RELEASE_DIR/build-$arch/Build/Products/Release/$APP_NAME.app" "$dest/$APP_NAME.app"
  echo "Installed $dest/$APP_NAME.app"
}

case "$MODE" in
  build) build ;;
  install) install ;;
  verify) verify ;;
  *) die "usage: scripts/release-build.sh build|verify|install X.Y.Z" ;;
esac