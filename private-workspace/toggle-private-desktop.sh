#!/usr/bin/env bash
# Toggle between current workspace and the "Private" virtual desktop.
# Bound to Meta+Shift+P via private-workspace-toggle.desktop
set -u

RUNTIME="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
STATE="${RUNTIME}/private-workspace-return.num"
LOG="${RUNTIME}/private-workspace-toggle.log"
PRIVATE_NAME="${PRIVATE_DESKTOP_NAME:-Private}"

log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >>"$LOG" 2>/dev/null || true; }

if ! command -v qdbus6 >/dev/null 2>&1; then
  log "ERROR: qdbus6 not found"
  exit 1
fi

# Current desktop number (1-based) — KWin /KWin.currentDesktop
current_num() {
  qdbus6 org.kde.KWin /KWin org.kde.KWin.currentDesktop 2>/dev/null | awk '{print $NF}'
}

# Print lines: NUM|UUID|NAME  (NUM is 1-based for setCurrentDesktop)
list_desktops() {
  python3 - <<'PY'
import subprocess, re
out = subprocess.check_output(
    ["qdbus6", "--literal", "org.kde.KWin", "/VirtualDesktopManager",
     "org.freedesktop.DBus.Properties.Get",
     "org.kde.KWin.VirtualDesktopManager", "desktops"],
    text=True,
)
# (uss) zero-based index, "uuid", "name"
for m in re.finditer(r'\[Argument: \(uss\) (\d+), "([^"]+)", "([^"]+)"\]', out):
    z = int(m.group(1))
    print(f"{z+1}|{m.group(2)}|{m.group(3)}")
PY
}

private_num() {
  list_desktops | while IFS='|' read -r num uuid name; do
    if [[ "${name,,}" == "${PRIVATE_NAME,,}" ]]; then
      printf '%s\n' "$num"
      return 0
    fi
  done
}

ensure_private() {
  local n count
  n=$(private_num || true)
  if [[ -n "${n:-}" ]]; then
    printf '%s\n' "$n"
    return 0
  fi
  count=$(qdbus6 org.kde.KWin /VirtualDesktopManager \
    org.freedesktop.DBus.Properties.Get \
    org.kde.KWin.VirtualDesktopManager count 2>/dev/null | awk '{print $NF}')
  count=${count:-5}
  qdbus6 org.kde.KWin /VirtualDesktopManager \
    org.kde.KWin.VirtualDesktopManager.createDesktop "$count" "$PRIVATE_NAME" >/dev/null 2>&1 || true
  sleep 0.25
  private_num
}

set_desktop_num() {
  local n="$1"
  qdbus6 org.kde.KWin /KWin org.kde.KWin.setCurrentDesktop "$n" >/dev/null 2>&1
}

CUR=$(current_num)
PRIV=$(ensure_private)

if [[ -z "${PRIV:-}" ]]; then
  log "ERROR: could not find/create Private desktop"
  exit 1
fi

if [[ "$CUR" == "$PRIV" ]]; then
  BACK=""
  if [[ -f "$STATE" ]]; then
    BACK=$(cat "$STATE" 2>/dev/null || true)
  fi
  # validate back is a positive integer and not Private
  if ! [[ "${BACK:-}" =~ ^[0-9]+$ ]] || [[ "$BACK" == "$PRIV" ]]; then
    BACK=$(list_desktops | while IFS='|' read -r num uuid name; do
      if [[ "$num" != "$PRIV" ]]; then
        printf '%s\n' "$num"
        break
      fi
    done)
  fi
  if [[ -n "${BACK:-}" ]]; then
    set_desktop_num "$BACK"
    log "back to desktop #$BACK (from Private #$PRIV)"
  else
    log "ERROR: no return desktop"
    exit 1
  fi
else
  printf '%s\n' "$CUR" >"$STATE"
  set_desktop_num "$PRIV"

  # Unminimize / show Chromium keep-alive on Private
  REVEAL_JS="${REVEAL_JS:-$HOME/Desktop/kwin_scripts/private-workspace/reveal-chromium-on-private.js}"
  if [[ -f "$REVEAL_JS" ]]; then
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript privateReveal >/dev/null 2>&1 || true
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$REVEAL_JS" privateReveal >/dev/null 2>&1 || true
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null 2>&1 || true
  fi
  log "to Private #$PRIV (from #$CUR)"
fi
