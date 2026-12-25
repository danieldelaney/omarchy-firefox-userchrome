#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOKENS_FILE="${HOME}/.local/state/omarchy/current/firefox-userchrome-tokens.css"
CUSTOM_TOKENS=false
INSTALL_HOOKS=true
PROFILE=""

usage() {
  cat <<EOF
Usage: $(basename "$0") [options] [firefox-profile-path]

Options:
  --tokens <path>  Use a custom generated tokens CSS file instead of the Omarchy default
  --no-hooks       Skip installing ~/.config/omarchy/hooks/ scripts
  -h, --help       Show this help
EOF
}

while (( $# > 0 )); do
  case "$1" in
    --tokens)
      TOKENS_FILE="$2"
      CUSTOM_TOKENS=true
      shift 2
      ;;
    --no-hooks)
      INSTALL_HOOKS=false
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      PROFILE="$1"
      shift
      ;;
  esac
done

find_default_profile() {
  local base rel
  for base in \
    "$HOME/.mozilla/firefox" \
    "$HOME/.config/mozilla/firefox" \
    "$HOME/.var/app/org.mozilla.firefox/.mozilla/firefox" \
    "$HOME/.var/app/org.mozilla.firefox/config/mozilla/firefox"
  do
    if [[ -f "$base/installs.ini" ]]; then
      rel="$(awk -F= '/^Default=/{print $2; exit}' "$base/installs.ini" 2>/dev/null || true)"
      if [[ -n "$rel" && -d "$base/$rel" ]]; then
        echo "$base/$rel"
        return 0
      fi
    fi
    if [[ -f "$base/profiles.ini" ]]; then
      rel="$(awk -F= '
        /^\[Profile/ { path=""; is_def=0 }
        /^Path=/ { path=$2 }
        /^Default=1$/ { is_def=1 }
        is_def && path != "" { print path; exit }
      ' "$base/profiles.ini" 2>/dev/null || true)"
      if [[ -n "$rel" && -d "$base/$rel" ]]; then
        echo "$base/$rel"
        return 0
      fi
    fi
  done
  return 1
}

if [[ -z "$PROFILE" ]]; then
  PROFILE="$(find_default_profile || true)"
fi
if [[ -z "$PROFILE" || ! -d "$PROFILE" ]]; then
  echo "Could not detect a Firefox profile." >&2
  echo "Usage: $0 /path/to/firefox-profile" >&2
  exit 1
fi

# Generate current tokens if an active Omarchy theme is available
if [[ "$CUSTOM_TOKENS" == "false" || ! -f "$TOKENS_FILE" ]]; then
  if [[ -f "${HOME}/.local/state/omarchy/current/theme/colors.toml" ]] && command -v omarchy-theme-color >/dev/null 2>&1; then
    "$DIR/sync.sh" --output "$TOKENS_FILE"
  elif [[ ! -f "$TOKENS_FILE" ]]; then
    echo "Warning: No active Omarchy theme detected; run ./sync.sh once Omarchy is active." >&2
  fi
fi

# Install Omarchy hooks so theme and font changes stay in sync automatically
if [[ "$INSTALL_HOOKS" == "true" ]] && command -v omarchy-hook >/dev/null 2>&1; then
  for hook in theme-set font-set; do
    hook_dir="${HOME}/.config/omarchy/hooks/${hook}.d"
    hook_file="${hook_dir}/omarchy-firefox-userchrome"
    mkdir -p "$hook_dir"
    cat > "$hook_file" <<EOF
#!/usr/bin/env bash
exec "$DIR/sync.sh"
EOF
    chmod +x "$hook_file"
  done
  echo "Installed Omarchy hooks in: ${HOME}/.config/omarchy/hooks/{theme-set,font-set}.d"
fi

mkdir -p "$PROFILE/chrome"

CSS_SRC="$DIR/chrome/omarchy.css"
CSS_MODULE="$PROFILE/chrome/omarchy.css"
CSS_TOKENS="$PROFILE/chrome/omarchy-tokens.css"
CSS_MAIN="$PROFILE/chrome/userChrome.css"
CSS_BEGIN="/* BEGIN omarchy-firefox-userchrome */"
CSS_END="/* END omarchy-firefox-userchrome */"

ln -sfn "$CSS_SRC" "$CSS_MODULE"
ln -sfn "$TOKENS_FILE" "$CSS_TOKENS"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

TMP_CSS_REST="$TMP_DIR/userChrome.rest.css"
TMP_CSS_OUT="$TMP_DIR/userChrome.out.css"
: > "$TMP_CSS_REST"

if [[ -f "$CSS_MAIN" ]]; then
  awk -v b="$CSS_BEGIN" -v e="$CSS_END" '
    $0 == b { skip=1; next }
    $0 == e { skip=0; next }
    !skip { print }
  ' "$CSS_MAIN" > "$TMP_CSS_REST"
fi

# Place @import after any leading @charset line, and before all other rules
{
  if head -n 1 "$TMP_CSS_REST" | grep -qE '^@charset[[:space:]]'; then
    head -n 1 "$TMP_CSS_REST"
    printf '%s\n@import "omarchy-tokens.css";\n@import "omarchy.css";\n%s\n' "$CSS_BEGIN" "$CSS_END"
    tail -n +2 "$TMP_CSS_REST"
  else
    printf '%s\n@import "omarchy-tokens.css";\n@import "omarchy.css";\n%s\n' "$CSS_BEGIN" "$CSS_END"
    cat "$TMP_CSS_REST"
  fi
} > "$TMP_CSS_OUT"
mv "$TMP_CSS_OUT" "$CSS_MAIN"

USER_JS="$PROFILE/user.js"
BEGIN_MARK="// BEGIN omarchy-firefox-userchrome"
END_MARK="// END omarchy-firefox-userchrome"
TMP_JS_REST="$TMP_DIR/user.rest.js"
TMP_JS_OUT="$TMP_DIR/user.out.js"
: > "$TMP_JS_REST"

if [[ -f "$USER_JS" ]]; then
  awk -v b="$BEGIN_MARK" -v e="$END_MARK" '
    $0 == b { skip=1; next }
    $0 == e { skip=0; next }
    !skip { print }
  ' "$USER_JS" > "$TMP_JS_REST"
fi

{
  cat "$TMP_JS_REST"
  echo "$BEGIN_MARK"
  cat "$DIR/user.js"
  echo "$END_MARK"
} > "$TMP_JS_OUT"
mv "$TMP_JS_OUT" "$USER_JS"

echo "Installed omarchy-firefox-userchrome into: $PROFILE"
echo "Restart Firefox to apply."
