#!/usr/bin/env bash
# Apply blur backend + strength for Clear Transparency.
# Usage:
#   apply-blur.sh enable  <strength 0-15> <noise 0-15> [exclude csv] [force_all 0|1] [prefer_force 0|1]
#   apply-blur.sh disable
set -euo pipefail

ACTION="${1:-enable}"
STRENGTH="${2:-10}"
NOISE="${3:-3}"
EXCLUDE_CSV="${4:-}"
FORCE_ALL="${5:-1}"
PREFER_FORCE="${6:-1}"

log() { echo "clear-transparency-blur: $*" >&2; }

has_qdbus() { command -v qdbus6 >/dev/null 2>&1; }
has_kwrite() { command -v kwriteconfig6 >/dev/null 2>&1; }

effect_supported() {
    local name="$1"
    has_qdbus || return 1
    qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.isEffectSupported "$name" 2>/dev/null | grep -qi true
}

effect_loaded() {
    local name="$1"
    has_qdbus || return 1
    qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.isEffectLoaded "$name" 2>/dev/null | grep -qi true
}

load_effect() {
    local name="$1"
    has_qdbus || return 1
    qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect "$name" >/dev/null 2>&1 || true
    qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect "$name" >/dev/null 2>&1 || true
}

unload_effect() {
    local name="$1"
    has_qdbus || return 1
    qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect "$name" >/dev/null 2>&1 || true
}

write_cfg() {
    local group="$1" key="$2" value="$3"
    has_kwrite || return 0
    kwriteconfig6 --file kwinrc --group "$group" --key "$key" "$value"
}

csv_to_lines() {
    local csv="$1"
    if [[ -z "$csv" ]]; then
        printf ""
        return
    fi
    # shellcheck disable=SC2001
    echo "$csv" | sed 's/,/\n/g' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | sed '/^$/d'
}

if [[ "$ACTION" == "disable" ]]; then
    unload_effect forceblur
    unload_effect blur
    write_cfg Plugins blurEnabled false
    write_cfg Plugins forceblurEnabled false
    log "disabled"
    echo "backend=none"
    exit 0
fi

# Clamp
if (( STRENGTH < 0 )); then STRENGTH=0; fi
if (( STRENGTH > 15 )); then STRENGTH=15; fi
if (( NOISE < 0 )); then NOISE=0; fi
if (( NOISE > 15 )); then NOISE=15; fi

EXCLUDE_LINES="$(csv_to_lines "$EXCLUDE_CSV")"

# Stock blur settings
write_cfg Effect-blur BlurStrength "$STRENGTH"
write_cfg Effect-blur NoiseStrength "$NOISE"

# Better Blur / forceblur settings (Effect-blurplus)
write_cfg Effect-blurplus BlurStrength "$STRENGTH"
write_cfg Effect-blurplus NoiseStrength "$NOISE"
write_cfg Effect-blurplus TransparentBlur true
write_cfg Effect-blurplus BlurDecorations true

if [[ "$FORCE_ALL" == "1" ]]; then
    # Blacklist mode: classes listed are NOT force-blurred; everything else is
    write_cfg Effect-blurplus BlurMatching false
    write_cfg Effect-blurplus BlurNonMatching true
    write_cfg Effect-blurplus WindowClasses "$EXCLUDE_LINES"
else
    write_cfg Effect-blurplus BlurMatching false
    write_cfg Effect-blurplus BlurNonMatching true
    write_cfg Effect-blurplus WindowClasses "$EXCLUDE_LINES"
fi

BACKEND="none"

if [[ "$PREFER_FORCE" == "1" ]] && effect_supported forceblur; then
    unload_effect blur
    write_cfg Plugins blurEnabled false
    write_cfg Plugins forceblurEnabled true
    load_effect forceblur
    BACKEND="forceblur"
    log "enabled Better Blur (forceblur) strength=$STRENGTH noise=$NOISE"
elif effect_supported blur; then
    write_cfg Plugins blurEnabled true
    load_effect blur
    BACKEND="blur"
    log "enabled stock Blur strength=$STRENGTH noise=$NOISE"
    log "tip: install kwin-effects-forceblur for full force-blur on Wayland"
else
    log "no blur effect supported"
fi

echo "backend=$BACKEND"
