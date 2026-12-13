#!/usr/bin/env bash
# Build per-arch release DMGs and checksums.txt, or verify them.
# Usage: scripts/release-build.sh build|verify X.Y.Z
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

MODE="${1:-}"
VERSION="${2:-}"
APP_NAME="Mousecape"
PROJECT="Mousecape/Mousecape.xcodeproj"
SCHEME="Mousecape"
RELEASE_DIR="release"

die() { echo "error: $*" >&2; exit 1; }

[[ -n "$VERSION" ]] || die "usage: scripts/release-build.sh build|verify X.Y.Z"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] || die "invalid version: $VERSION"
command -v create-dmg >/dev/null || die "create-dmg not found (brew install create-dmg)"

build_one() {
  local arch="$1"
  local derived="$RELEASE_DIR/build-$arch"
  local products="$derived/Build/Products/Release"
  local app="$products/$APP_NAME.app"
  local dmg="$RELEASE_DIR/$APP_NAME-$VERSION-$arch.dmg"
  local staging="$RELEASE_DIR/staging-$arch"

  echo "== $arch: xcodebuild =="
  xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
    -derivedDataPath "$derived" \
    ARCHS="$arch" ONLY_ACTIVE_ARCH=YES \
    MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION=1 \
    CODE_SIGN_IDENTITY="-" CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM='' \
    build >/dev/null
  [[ -d "$app" ]] || die "built app not found at $app"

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

case "$MODE" in
  build) build ;;
  verify) verify ;;
  *) die "usage: scripts/release-build.sh build|verify X.Y.Z" ;;
esac
