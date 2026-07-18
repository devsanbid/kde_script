#!/usr/bin/env bash
# Install or update Clear Transparency + apply blur settings.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_ID="clear-transparency"
TOOLS="${SCRIPT_DIR}/contents/tools/apply-blur.sh"

echo "==> Installing Clear Transparency from ${SCRIPT_DIR}"

if ! command -v kpackagetool6 >/dev/null 2>&1; then
    echo "Error: kpackagetool6 not found (Plasma 6 required)." >&2
    exit 1
fi

chmod +x "${TOOLS}" 2>/dev/null || true
chmod +x "${SCRIPT_DIR}/install.sh" 2>/dev/null || true

if kpackagetool6 --type KWin/Script --show "${PKG_ID}" >/dev/null 2>&1; then
    echo "==> Upgrading package"
    kpackagetool6 --type KWin/Script --upgrade "${SCRIPT_DIR}"
else
    echo "==> Installing package"
    kpackagetool6 --type KWin/Script --install "${SCRIPT_DIR}"
fi

# Ensure tools script is executable in install location
INSTALLED_TOOLS="${HOME}/.local/share/kwin/scripts/${PKG_ID}/contents/tools/apply-blur.sh"
if [[ -f "${INSTALLED_TOOLS}" ]]; then
    chmod +x "${INSTALLED_TOOLS}"
fi

if command -v kwriteconfig6 >/dev/null 2>&1; then
    kwriteconfig6 --file kwinrc --group Plugins --key "${PKG_ID}Enabled" true
    echo "==> Enabled ${PKG_ID} in kwinrc"
fi

# Read script config (defaults if unset) and apply blur backend now
cfg() {
    # usage: cfg <key> <default>
    local key="$1" def="$2" val
    val="$(kreadconfig6 --file kwinrc --group Script-clear-transparency --key "$key" 2>/dev/null || true)"
    if [[ -z "$val" ]]; then
        printf '%s' "$def"
    else
        printf '%s' "$val"
    fi
}

ACTIVE="$(cfg activeOpacity 90)"
INACTIVE="$(cfg inactiveOpacity 80)"
ENABLE_BLUR="$(cfg enableBlur true)"
STRENGTH="$(cfg blurStrength 10)"
NOISE="$(cfg noiseStrength 3)"
PREFER_FORCE="$(cfg preferForceBlur true)"
FORCE_ALL="$(cfg forceBlurAll true)"
EXCLUDE="$(cfg excludeList "mpv,vlc,steam,org.kde.spectacle,org.kde.krunner")"

bool01() {
    case "${1,,}" in
        true|1|yes|on|"") echo 1 ;;  # empty -> treat as default-on for enable flags when used carefully
        *) echo 0 ;;
    esac
}

# For explicit false keys only
bool01_strict() {
    case "${1,,}" in
        true|1|yes|on) echo 1 ;;
        false|0|no|off) echo 0 ;;
        "") echo 1 ;; # missing key -> default enabled for blur features
        *) echo 1 ;;
    esac
}

if [[ "$(bool01_strict "$ENABLE_BLUR")" == "1" ]]; then
    echo "==> Applying blur settings (strength=${STRENGTH}, noise=${NOISE})"
    bash "${INSTALLED_TOOLS}" enable "${STRENGTH}" "${NOISE}" "${EXCLUDE}" \
        "$(bool01_strict "$FORCE_ALL")" "$(bool01_strict "$PREFER_FORCE")" || true
else
    bash "${INSTALLED_TOOLS}" disable || true
fi

# Reload script
if command -v qdbus6 >/dev/null 2>&1; then
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "${PKG_ID}" 2>/dev/null || true
    qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure 2>/dev/null || true
    sleep 0.4
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start 2>/dev/null || true
    sleep 0.4
    if qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded "${PKG_ID}" 2>/dev/null | grep -qi true; then
        echo "==> Script loaded"
    else
        # Declarative scripts load via start() when enabled in kwinrc
        qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start 2>/dev/null || true
        echo "==> Scripting restarted (enable in System Settings if needed)"
    fi
fi

# Tip about Better Blur on Wayland
if command -v qdbus6 >/dev/null 2>&1; then
    if ! qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.isEffectSupported forceblur 2>/dev/null | grep -qi true; then
        echo ""
        echo "Note (Wayland): stock Blur only blurs apps that request it."
        echo "For frosted glass on ALL windows, install Better Blur:"
        echo "  yay -S kwin-effects-forceblur-git"
        echo "Then re-run: ./install.sh"
    fi
fi

echo ""
echo "Done."
echo "  System Settings → Window Management → KWin Scripts → Clear Transparency"
echo "  Shortcuts: Meta+Alt+PageUp/Down (opacity), T (toggle), B (blur)"
echo "  Current opacity defaults: active=${ACTIVE}% inactive=${INACTIVE}%"
