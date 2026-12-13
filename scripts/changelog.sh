#!/usr/bin/env bash
# Usage: scripts/changelog.sh notes X.Y.Z  -> prints the CHANGELOG.md section for that version.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${2:-}"
[[ -n "$VERSION" ]] || { echo "usage: scripts/changelog.sh notes X.Y.Z" >&2; exit 1; }

awk -v ver="$VERSION" '
  $0 ~ "^## \\[" ver "\\]" { in_section = 1; next }
  in_section && /^## \[/ { in_section = 0 }
  in_section { print }
' "$ROOT/CHANGELOG.md" | sed -e 's/^[[:space:]]*$//' -e '/./,$!d'
