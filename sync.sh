#!/usr/bin/env bash
set -euo pipefail

# Generate Firefox CSS custom properties from the active Omarchy theme,
# shell.toml typography scale, and live Hyprland border/corner settings.

THEME_DIR="${HOME}/.local/state/omarchy/current/theme"
OUT_FILE="${HOME}/.local/state/omarchy/current/firefox-userchrome-tokens.css"
RADIUS_OVERRIDE=""
BORDER_WIDTH_OVERRIDE=""
ACTIVE_BORDER_OVERRIDE=""
FONT_SIZE_OVERRIDE=""

usage() {
  cat <<EOF
Usage: $(basename "$0") [options]

Options:
  --theme <dir>          Read colors.toml / shell.toml from <dir> instead of current theme
  --output <path>        Write generated CSS tokens to <path>
  --radius <px>          Override Hyprland decoration:rounding (integer px)
  --border-width <px>    Override Hyprland general:border_size (integer px)
  --active-border <hex>  Override Hyprland general:col.active_border (#rrggbb)
  --font-size <px>       Override Omarchy shell [font] base-size (integer px)
  -h, --help             Show this help
EOF
}

while (( $# > 0 )); do
  case "$1" in
    --theme)
      THEME_DIR="$2"
      shift 2
      ;;
    --output)
      OUT_FILE="$2"
      shift 2
      ;;
    --radius)
      RADIUS_OVERRIDE="$2"
      shift 2
      ;;
    --border-width)
      BORDER_WIDTH_OVERRIDE="$2"
      shift 2
      ;;
    --active-border)
      ACTIVE_BORDER_OVERRIDE="$2"
      shift 2
      ;;
    --font-size)
      FONT_SIZE_OVERRIDE="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      # Ignore positional arguments (e.g. theme/font name passed by omarchy-hook)
      shift
      ;;
  esac
done

COLORS_FILE="$THEME_DIR/colors.toml"
if [[ ! -f "$COLORS_FILE" ]]; then
  echo "Omarchy theme colors not found: $COLORS_FILE" >&2
  exit 1
fi

if ! command -v omarchy-theme-color >/dev/null 2>&1; then
  echo "omarchy-theme-color is required but was not found on PATH." >&2
  exit 1
fi

declare -A C=()
while IFS=$'\t' read -r key value; do
  [[ -n "$key" ]] && C[$key]="$value"
done < <(omarchy-theme-color --file "$COLORS_FILE" --all)

bg="${C[background]:-#1a1b26}"
dark_bg="${C[dark_background]:-$bg}"
lighter_bg="${C[lighter_background]:-$bg}"
fg="${C[foreground]:-#a9b1d6}"
bright_fg="${C[bright_foreground]:-$fg}"
dark_fg="${C[dark_foreground]:-$fg}"
accent="${C[accent]:-$fg}"
muted="${C[muted]:-$dark_fg}"
selection="${C[selection_background]:-${C[selection]:-$muted}}"
selection_fg="${C[selection_foreground]:-$bright_fg}"
red="${C[red]:-#f7768e}"
green="${C[green]:-#9ece6a}"
yellow="${C[yellow]:-#e0af68}"
blue="${C[blue]:-$accent}"
cyan="${C[cyan]:-$accent}"
magenta="${C[magenta]:-$accent}"
mode="${C[mode]:-dark}"
[[ "$mode" == "light" ]] || mode="dark"

# Query Hyprland live options (matching omarchy-theme-set-t3code's instance fallback).
hypr_getoption() {
  local opt="$1"
  command -v hyprctl >/dev/null 2>&1 || return 1
  local instance=()
  [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || instance=(--instance 0)
  hyprctl "${instance[@]}" -j getoption "$opt" 2>/dev/null
}

read_shell_font_base_size() {
  local file="$1"
  [[ -f "$file" ]] || return 1
  awk '
    /^[[:space:]]*\[/ { in_font = ($0 ~ /^[[:space:]]*\[font\]([[:space:]]|$)/); next }
    in_font && /^[[:space:]]*base-size[[:space:]]*=/ {
      v = $0
      sub(/^[^=]*=[[:space:]]*/, "", v)
      sub(/[[:space:]]*(#.*)?$/, "", v)
      if (v ~ /^[0-9]+$/) { print v; exit }
    }
  ' "$file"
}

resolve_radius() {
  if [[ -n "$RADIUS_OVERRIDE" ]]; then
    echo "$RADIUS_OVERRIDE"
    return
  fi
  local json val=""
  if json="$(hypr_getoption decoration:rounding 2>/dev/null || true)" && [[ -n "$json" ]]; then
    if command -v jq >/dev/null 2>&1; then
      val="$(jq -r '.int // empty' <<<"$json" 2>/dev/null || true)"
    else
      val="$(sed -n 's/.*"int"[[:space:]]*:[[:space:]]*\([0-9]\+\).*/\1/p' <<<"$json" | head -n1)"
    fi
  fi
  [[ "$val" =~ ^[0-9]+$ ]] || val=0
  echo "$val"
}

resolve_border_width() {
  if [[ -n "$BORDER_WIDTH_OVERRIDE" ]]; then
    echo "$BORDER_WIDTH_OVERRIDE"
    return
  fi
  local json val=""
  if json="$(hypr_getoption general:border_size 2>/dev/null || true)" && [[ -n "$json" ]]; then
    if command -v jq >/dev/null 2>&1; then
      val="$(jq -r '.int // empty' <<<"$json" 2>/dev/null || true)"
    else
      val="$(sed -n 's/.*"int"[[:space:]]*:[[:space:]]*\([0-9]\+\).*/\1/p' <<<"$json" | head -n1)"
    fi
  fi
  [[ "$val" =~ ^[0-9]+$ ]] || val=2
  (( val < 1 )) && val=1
  echo "$val"
}

# Hyprland reports general:col.active_border as `.gradient`, e.g. "ff8d8d8d 0deg"
# or "ee33ccff ee00ff99 45deg", where each stop is AARRGGBB hex.
resolve_active_border() {
  if [[ -n "$ACTIVE_BORDER_OVERRIDE" ]]; then
    echo "$ACTIVE_BORDER_OVERRIDE"
    return
  fi
  local json grad="" first=""
  if json="$(hypr_getoption general:col.active_border 2>/dev/null || true)" && [[ -n "$json" ]]; then
    if command -v jq >/dev/null 2>&1; then
      grad="$(jq -r '.gradient // empty' <<<"$json" 2>/dev/null || true)"
    else
      grad="$(sed -n 's/.*"gradient"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' <<<"$json" | head -n1)"
    fi
    first="${grad%% *}"
    if [[ "$first" =~ ^[0-9A-Fa-f]{8}$ ]]; then
      echo "#${first:2:6}"
      return
    fi
  fi
  # Fallback to theme's hyprland_active_border if defined as a hex color, else foreground.
  local fallback="${C[hyprland_active_border]:-}"
  if [[ "$fallback" =~ ^#[0-9A-Fa-f]{6}$ ]]; then
    echo "$fallback"
  else
    echo "$fg"
  fi
}

resolve_font_size() {
  if [[ -n "$FONT_SIZE_OVERRIDE" ]]; then
    echo "$FONT_SIZE_OVERRIDE"
    return
  fi
  local sz=""
  sz="$(read_shell_font_base_size "$HOME/.config/omarchy/shell.toml" || true)"
  if [[ -z "$sz" ]]; then
    sz="$(read_shell_font_base_size "$THEME_DIR/shell.toml" || true)"
  fi
  [[ "$sz" =~ ^[0-9]+$ ]] || sz=12
  echo "$sz"
}

radius="$(resolve_radius)"
border_width="$(resolve_border_width)"
active_border="$(resolve_active_border)"
font_size="$(resolve_font_size)"

mkdir -p "$(dirname "$OUT_FILE")"
tmp="$(mktemp "$OUT_FILE.XXXXXX")"
trap 'rm -f "$tmp"' EXIT

cat > "$tmp" <<EOF
/* Auto-generated by omarchy-firefox-userchrome/sync.sh — do not edit by hand. */

:root {
  --omarchy-color-scheme: ${mode};

  /* Core palette (colors.toml) */
  --omarchy-bg: ${bg};
  --omarchy-dark-bg: ${dark_bg};
  --omarchy-lighter-bg: ${lighter_bg};
  --omarchy-fg: ${fg};
  --omarchy-bright-fg: ${bright_fg};
  --omarchy-dark-fg: ${dark_fg};
  --omarchy-accent: ${accent};
  --omarchy-muted: ${muted};
  --omarchy-selection: ${selection};
  --omarchy-selection-fg: ${selection_fg};
  --omarchy-red: ${red};
  --omarchy-green: ${green};
  --omarchy-yellow: ${yellow};
  --omarchy-blue: ${blue};
  --omarchy-cyan: ${cyan};
  --omarchy-magenta: ${magenta};

  /* Structural tokens (Hyprland + Omarchy shell.toml) */
  --omarchy-radius: ${radius}px;
  --omarchy-radius-inner: $(( radius > 2 ? radius - 2 : 0 ))px;
  --omarchy-popup-border-width: ${border_width}px;
  --omarchy-active-border: ${active_border};
  --omarchy-font-size: ${font_size}px;
}
EOF

# When Hyprland corners are sharp (rounding = 0), force square geometry on
# stubborn Proton/Nova pills and buttons that ignore radius tokens.
if (( radius == 0 )); then
  cat >> "$tmp" <<'EOF'

/* Sharp corners mode (decoration:rounding = 0) */
#navigator-toolbox *,
#urlbar,
#urlbar *,
.urlbarView *,
menupopup,
menupopup::part(content),
menupopup *,
panel,
panel::part(content),
panel *,
tooltip,
findbar,
findbar *,
#sidebar-box *,
#statuspanel-label {
  border-radius: 0 !important;
}
EOF
fi

mv "$tmp" "$OUT_FILE"
