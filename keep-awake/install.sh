#!/usr/bin/env bash
# Install Keep Awake panel widget (Plasma 6 plasmoid)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_ID="org.sanbid.keepawake"

echo "==> Installing Keep Awake plasmoid from ${SCRIPT_DIR}"

if ! command -v kpackagetool6 >/dev/null 2>&1; then
    echo "Error: kpackagetool6 not found (Plasma 6 required)." >&2
    exit 1
fi

if kpackagetool6 --type Plasma/Applet --show "${PKG_ID}" >/dev/null 2>&1; then
    echo "==> Upgrading existing applet"
    kpackagetool6 --type Plasma/Applet --upgrade "${SCRIPT_DIR}"
else
    echo "==> Installing applet"
    kpackagetool6 --type Plasma/Applet --install "${SCRIPT_DIR}"
fi

echo ""
echo "Done. Add it to your panel:"
echo "  1. Right-click panel → Add or manage widgets"
echo "  2. Search for: Keep Awake"
echo "  3. Drag onto the panel"
echo ""
echo "Click the icon to toggle. Bright icon = awake (no sleep)."
echo "If the widget list does not refresh, run: plasmashell --replace &"
echo ""
