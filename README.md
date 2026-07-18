# KDE scripts & widgets

Custom KWin scripts and Plasma applets for productive Plasma 6 use.

## Projects

| Path | What |
|------|------|
| [clear-transparency/](clear-transparency/) | KWin: transparent tiled windows |
| [keep-awake/](keep-awake/) | Panel widget: keep screen awake |
| [private-workspace/](private-workspace/) | KWin: **Private** desktop (#9) for keep-alive apps · Meta+Shift+P |
| [compact-pager-5/](compact-pager-5/) | Panel pager showing **only desktops 1–5** |

## Private workspace apps

On login, these start on **Private (#9)**:

- Chromium (warm browser)
- Dolphin
- System Settings
- VSCodium (Wayland)

**Meta+Shift+P** toggles Private ↔ previous desktop.

Pager shows only **1–5** so the panel stays narrow. Desktops 6–8 + Private still exist; open Private via the shortcut.

## Quick install

```bash
cd ~/Desktop/kwin_scripts/private-workspace && ./install.sh
cd ~/Desktop/kwin_scripts/compact-pager-5 && ./install.sh
systemctl --user enable --now chromium-keepalive.service
```
