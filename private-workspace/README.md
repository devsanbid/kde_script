# Private Workspace (Chromium)

KWin script (Plasma 6) that:

1. Ensures a virtual desktop named **Private** exists  
2. Detects Chromium keep-alive windows (title contains `ChromiumPreload`)  
3. Moves them to **Private**, minimizes them, hides from taskbar / Alt+Tab  
4. **Does not** switch your current workspace

Together with `chromium-keepalive.service`, Chromium starts at login on the Private desktop so you never see the “running in the background” page on your main workspace.

## Shortcut

| Keys | Action |
|------|--------|
| **Meta+Shift+P** | Go to **Private** workspace |
| **Meta+Shift+P** again | Return to the workspace you came from |

Rebind in: **System Settings → Keyboard → Shortcuts → KWin**  
(search for *Private Workspace*).

## Install

```bash
cd ~/Desktop/kwin_scripts/private-workspace
./install.sh
```

## Uninstall

```bash
kpackagetool6 --type KWin/Script --remove private-workspace
kwriteconfig6 --file kwinrc --group Plugins --key private-workspaceEnabled false
qdbus6 org.kde.KWin /KWin reconfigure
```

## Related

- Keep-alive service: `systemctl --user status chromium-keepalive`
- Preload page: `~/.local/share/chromium-preload/preload.html`

## Shortcut not under “KWin”?

Plasma shows KWin script shortcuts under the **KWin** application entry
(search box: type `KWin` or `Private`).

This package also installs a visible command shortcut:

- **Name:** Toggle Private Workspace  
- **Keys:** Meta+Shift+P  
- **Script:** `toggle-private-desktop.sh`

Find it in:

**System Settings → Keyboard → Shortcuts** → search **`Private`** or **`Toggle Private`**

Or run once:
```bash
~/Desktop/kwin_scripts/private-workspace/toggle-private-desktop.sh
```

## Desktop number

**Private** is virtual desktop **#9** (so it does not sit on #6 which is used often).
Meta+Shift+P always finds it by **name** (`Private`), not by number.
