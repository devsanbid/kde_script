#!/usr/bin/env bash
# Install / upgrade Private Workspace KWin script and ensure "Private" desktop exists.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ID="private-workspace"
NAME="Private"

echo "==> Ensuring virtual desktop named '${NAME}' exists"
if command -v qdbus6 >/dev/null 2>&1; then
  DESKTOPS=$(qdbus6 --literal org.kde.KWin /VirtualDesktopManager \
    org.freedesktop.DBus.Properties.Get \
    org.kde.KWin.VirtualDesktopManager desktops 2>/dev/null || true)
  if echo "$DESKTOPS" | grep -qi "\"${NAME}\""; then
    echo "    desktop '${NAME}' already present"
  else
    # Append at the end (position = current count)
    COUNT=$(qdbus6 org.kde.KWin /VirtualDesktopManager \
      org.freedesktop.DBus.Properties.Get \
      org.kde.KWin.VirtualDesktopManager count 2>/dev/null | awk '{print $NF}')
    COUNT=${COUNT:-5}
    echo "    creating desktop '${NAME}' at position ${COUNT}"
    qdbus6 org.kde.KWin /VirtualDesktopManager \
      org.kde.KWin.VirtualDesktopManager.createDesktop "$COUNT" "$NAME" || true
  fi
else
  echo "    qdbus6 not found — create a desktop named Private manually in System Settings"
fi

echo "==> Installing KWin script"
if kpackagetool6 --type KWin/Script --list 2>/dev/null | grep -q "${ID}"; then
  echo "    upgrading existing script"
  kpackagetool6 --type KWin/Script --upgrade "${SCRIPT_DIR}"
else
  echo "    installing new script"
  kpackagetool6 --type KWin/Script --install "${SCRIPT_DIR}"
fi

# Enable plugin in kwinrc
echo "==> Enabling script in KWin"
kwriteconfig6 --file kwinrc --group Plugins --key "${ID}Enabled" true
qdbus6 org.kde.KWin /KWin reconfigure 2>/dev/null || true

echo ""
echo "Done."
echo "  • Virtual desktop: ${NAME}"
echo "  • Script: ${ID}"
echo "  • Chromium keep-alive windows titled 'ChromiumPreload' are moved there and hidden."
echo ""
echo "Toggle in: System Settings → Window Management → KWin Scripts"
echo "Optional: reopen session if the script does not load immediately."
echo ""
