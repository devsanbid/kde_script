# Compact Pager (1–5 + app icons)

Panel widget that shows **only desktops 1–5** and small **app icons** on each
desktop that has running windows.

- Empty desktop → just the number  
- Apps open → icons under the number (max 3 + “+N”)  
- Hover → tooltip lists app names  
- Red dot → window wants attention  
- Green dot on the right → you are on Private (#9); use **Meta+Shift+P**

## Install

```bash
./install.sh
systemctl --user restart plasma-plasmashell.service
```

Or: right-click panel → Add widgets → “Compact Pager”.
