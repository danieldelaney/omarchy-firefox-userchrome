# omarchy-firefox-userchrome

A Firefox `userChrome.css` theme that matches Omarchy's actual desktop visual language — not just palette colors, but typography, Hyprland corner geometry, flat elevation, and crisp control/popup borders.

## What it syncs from Omarchy

- **Palette & light/dark mode** — resolves the active theme's `colors.toml` via `omarchy-theme-color` and derives Omarchy's shell surface states (`4%` normal, `8%` hover/focus, `18%` selected, `22%` pressed, `25%`/`40%` borders).
- **Typography** — uses the system `monospace` fontconfig alias (follows `omarchy font set` automatically) and reads `[font] base-size` from `~/.config/omarchy/shell.toml` / the active theme (`omarchy display text size`).
- **Corner geometry** — reads Hyprland's live `decoration:rounding` (`0px` sharp in most themes or `omarchy hyprland corners sharp`; `6px` in rounded themes like Solitude or `omarchy hyprland corners rounded`).
- **Borders & flat elevation** — strips Proton/Nova drop shadows and frames popups, menus, and the open address bar with Hyprland's `general:border_size` and `general:col.active_border`.

## Composable by design

Installs as `chrome/omarchy.css` + a marked `@import "omarchy.css";` block in `userChrome.css`, touching only visual styling — so it composes cleanly with layout stylesheets like `barefox` in either install order.

## Install & uninstall

Install into your default Firefox profile (or pass a profile path) and restart Firefox:

```bash
./install.sh
```

Installs hooks in `~/.config/omarchy/hooks/theme-set.d/` and `font-set.d/` so theme and font switches regenerate tokens automatically (Firefox reads `userChrome.css` at startup, so restart Firefox to pick up theme changes). After changing Hyprland corners (`omarchy hyprland corners ...`) or text size (`omarchy display text size ...`), run `./sync.sh` and restart Firefox.

Revert anytime:

```bash
./uninstall.sh
```
