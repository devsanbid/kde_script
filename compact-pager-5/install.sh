#!/usr/bin/env bash
set -euo pipefail
SRC="$(cd "$(dirname "$0")" && pwd)"
DEST="${HOME}/.local/share/plasma/plasmoids/org.sanbid.compactpager5"
mkdir -p "$DEST"
cp -a "$SRC/metadata.json" "$DEST/"
mkdir -p "$DEST/contents/ui"
cp -a "$SRC/contents/ui/main.qml" "$DEST/contents/ui/"
echo "Installed to $DEST"
echo "Replace the stock Pager in your panel with: Compact Pager (1–5)"
echo "Or re-run the setup script that swaps it automatically."
