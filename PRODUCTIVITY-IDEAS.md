# Productive KDE scripts & widgets — ideas for your setup

You already run **Krohnkite** (tiling) + **Clear Transparency** + (soon) **Keep Awake**. Here are high-value next builds, ordered by daily impact.

## High impact (do these next)

| Idea | Type | Why it helps |
|------|------|----------------|
| **Keep Awake** | Panel widget | Presentations, downloads, reading — done in this repo |
| **Focus / Pomodoro timer** | Panel widget | 25/5 timer with optional DND + “float only focus app” |
| **Scratchpad terminal** | KWin script | One shortcut drops a floating terminal (yakuake-style, but any app) |
| **Window rules helper** | KWin script | Auto-float media/settings; auto-tile code editors |
| **Clipboard history boost** | Widget + shortcut | Jump to last N clips; pin secrets-off list |
| **Activity per project** | Activity scripts | One activity = one browser profile + folder + terminal cwd |

## Great with Krohnkite

| Idea | Type | Notes |
|------|------|--------|
| **Named layouts per desktop** | KWin / Krohnkite config | Coding / Comm / Writing desktops |
| **Urgent window flash** | KWin script | Only flash if tiled & not active (less noise) |
| **Master size presets** | Shortcut script | 50/50, 60/40, 70/30 for main column |
| **App launch → force tile/float** | Window rules | Browser tile, calculator float (solid via Clear Transparency) |
| **Gap toggle** | KWin script | Zero gaps for focus, gaps for overview |

## Focus & notifications

| Idea | Type | Notes |
|------|------|--------|
| **Focus mode** | Widget | One click: DND on, gaps 0, opacity higher, float calc only |
| **Meeting mode** | Widget | Keep awake + mic mute indicator + DND |
| **Slack/Discord badge on panel** | Widget | Unread count without opening the app |
| **Do Not Disturb schedule** | Script | Auto DND evenings / deep work blocks |

## Files & projects

| Idea | Type | Notes |
|------|------|--------|
| **Project launcher** | Widget/KRunner | Open repo + editor + terminal in one action |
| **Recent projects** | KRunner plugin | Jump to git roots under `~/code` |
| **Screenshot → inbox folder** | Script | Spectacle save + notify + optional OCR |
| **Quick note** | Widget | Global shortcut → append to today’s markdown note |

## System / laptop

| Idea | Type | Notes |
|------|------|--------|
| **Battery guard** | Widget | Warn + dim + pause Krohnkite animations at 15% |
| **Night coding** | Widget | Night Light + warm theme + lower opacity |
| **VPN one-tap** | Widget | NetworkManager toggle with country icon |
| **Docked profile** | Script | On HDMI connect: external-only, different layout |

## Small KWin scripts (half-day builds)

1. **Center floating window** — Meta+C  
2. **Toggle opacity on active only** — override Clear Transparency temporarily  
3. **Send window to next empty desktop**  
4. **Minimize all but active (focus)**  
5. **Pin window above tiles** (keepAbove + float + solid)

## Suggested build order for *you*

1. **Keep Awake** ← you asked; built in `keep-awake/`  
2. **Scratchpad terminal** (pairs perfectly with Krohnkite)  
3. **Focus mode widget** (DND + keep awake + opacity)  
4. **Project launcher** (biggest weekly time save if you multi-repo)

## Tech cheat sheet

| Goal | Build as |
|------|----------|
| Panel button / status | **Plasma applet** (`Plasma/Applet`) |
| Window layout / opacity / float | **KWin script** (`KWin/Script`) |
| Global search action | **KRunner plugin** |
| File/automation | **.desktop** + script, or **systemd --user** timer |

## Already in this repo

- `clear-transparency/` — tiled transparent, float/dialog solid, blur  
- `keep-awake/` — panel keep-awake toggle  
