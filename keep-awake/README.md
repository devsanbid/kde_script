# Keep Awake

Plasma 6 **panel widget** that prevents the screen from blanking and the system from sleeping until you turn it off.

## Install

```bash
cd ~/Desktop/kwin_scripts/keep-awake
chmod +x install.sh
./install.sh
```

Then:

1. Right-click the panel → **Add Widgets**
2. Search **Keep Awake**
3. Drag it onto the panel
4. Click the icon to toggle

| Icon | State |
|------|--------|
| Brightness | **On** — stay awake |
| Suspend | **Off** — normal power saving |

## What it blocks

Uses KDE **PowerDevil PolicyAgent** + **ScreenSaver** D-Bus inhibitions:

- System sleep / suspend (optional)
- Screen blanking / DPMS off (optional)
- Optional periodic “user activity” nudge

Configure via widget settings (right-click → Configure Keep Awake).

## Uninstall

```bash
kpackagetool6 --type Plasma/Applet --remove org.sanbid.keepawake
```
