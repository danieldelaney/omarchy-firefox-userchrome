# omarchy-firefox-userchrome

A Firefox stylesheet that actually matches your Omarchy theme—colors, typography, borders, and corners.

![Default Firefox compared with omarchy-firefox-userchrome on Tokyo Night](assets/comparison.png)

Existing Omarchy themes for Firefox swap some colors, but leave Firefox's UI font, rounded pill tabs, drop shadows, and borders untouched—so the browser still looks out of place next to the rest of your desktop. omarchy-firefox-userchrome styles Firefox's tabs, address bar, menus, popups, tooltips, findbar, and built-in `about:` pages (new tab, private browsing, settings) from your active Omarchy theme and Hyprland settings. Regular websites are left untouched.

## What follows your desktop

![omarchy-firefox-userchrome across Tokyo Night, Vantablack, Solitude, and Catppuccin Latte](assets/themes.png)

- **Colors & light/dark mode** — follows your active Omarchy theme, including light themes.
- **Typography** — uses your Omarchy monospace font and display text size.
- **Corners** — stays sharp (`0px`) by default, and rounds automatically on themes like Solitude or `omarchy hyprland corners rounded`.
- **Borders & popups** — drops Firefox's shadows and frames menus, popups, and the address bar with your Hyprland active border.

## Install & uninstall

Install into your default Firefox profile (or pass a profile path) and restart Firefox:

```bash
./install.sh
```

Theme and font changes sync automatically via Omarchy hooks—restart Firefox to pick them up. If you change Hyprland corners or display text size, run `./sync.sh` and restart Firefox.

Installs via `@import` in `userChrome.css` and only touches visual styling, so it pairs cleanly with [barefox](https://github.com/danieldelaney/barefox) (zero-chrome tabs and address bar on demand):

```bash
git clone https://github.com/danieldelaney/barefox && ./barefox/install.sh
git clone https://github.com/danieldelaney/omarchy-firefox-userchrome && ./omarchy-firefox-userchrome/install.sh
```

Revert anytime:

```bash
./uninstall.sh
```
