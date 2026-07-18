# Clear Transparency

KWin script for **KDE Plasma 6** that makes application windows translucent and enables **background blur** (frosted glass look).

## Features

| Feature | Details |
|---------|---------|
| Opacity | Separate active / inactive levels |
| Blur | Enables KWin **Blur** (and **Better Blur** if installed) |
| Blur strength | Configurable 0–15 + noise |
| Safety | Skips panels, menus, tooltips, notifications |
| Fullscreen | Optional opaque fullscreen / maximized |
| Excludes | Comma-separated window classes |
| Shortcuts | Opacity, toggle transparency, toggle blur |

## Shortcuts

| Shortcut | Action |
|----------|--------|
| `Meta+Alt+Page_Up` | Increase opacity |
| `Meta+Alt+Page_Down` | Decrease opacity |
| `Meta+Alt+T` | Toggle transparency |
| `Meta+Alt+B` | Toggle blur |

## Opacity vs clear text

KWin fades the **whole window** (background and text). Keep opacity high (**85–95%**) so text stays readable.

## Blur backends

| Backend | Package | Notes |
|---------|---------|--------|
| **Stock Blur** | Built into Plasma | Enabled automatically |
| **Better Blur** | `kwin-effects-forceblur` | Force-blurs behind opaque apps (best on Wayland) |

On Wayland, stock Blur mainly affects apps that already request transparency. For frosted glass on **all** windows:

```bash
yay -S kwin-effects-forceblur-git
cd ~/Desktop/kwin_scripts/clear-transparency
./install.sh
```

Then leave **Prefer Better Blur** enabled in the script config.

## Install

```bash
cd ~/Desktop/kwin_scripts/clear-transparency
./install.sh
```

Configure:

**System Settings → Window Management → KWin Scripts → Clear Transparency**

Also check **System Settings → Desktop Effects → Blur** is on (the script enables it).

## Blur settings

| Option | Default | Meaning |
|--------|---------|---------|
| Enable background blur | on | Load blur + apply strength |
| Blur strength | 10 | 0 soft → 15 strong |
| Noise | 3 | Reduces banding |
| Prefer Better Blur | on | Use forceblur when installed |
| Force-blur all | on | Better Blur: blur everything except exclude list |

## Logs

```bash
journalctl --user -f | grep -i clear-transparency
```

## Uninstall

```bash
kpackagetool6 --type KWin/Script --remove clear-transparency
kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled false
qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure
```
