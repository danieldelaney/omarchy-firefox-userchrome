#!/usr/bin/env bash
set -euo pipefail

REMOVE_HOOKS=true
PROFILE=""

usage() {
  cat <<EOF
Usage: $(basename "$0") [options] [firefox-profile-path]

Options:
  --no-hooks   Leave ~/.config/omarchy/hooks/ untouched
  -h, --help   Show this help
EOF
}

while (( $# > 0 )); do
  case "$1" in
    --no-hooks)
      REMOVE_HOOKS=false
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

CSS_MODULE="$PROFILE/chrome/omarchy.css"
CSS_TOKENS="$PROFILE/chrome/omarchy-tokens.css"
CSS_MAIN="$PROFILE/chrome/userChrome.css"
CSS_BEGIN="/* BEGIN omarchy-firefox-userchrome */"
CSS_END="/* END omarchy-firefox-userchrome */"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

[[ -L "$CSS_MODULE" ]] && rm -f "$CSS_MODULE"
[[ -L "$CSS_TOKENS" ]] && rm -f "$CSS_TOKENS"

if [[ -f "$CSS_MAIN" ]]; then
  TMP_CSS="$TMP_DIR/userChrome.css"
  awk -v b="$CSS_BEGIN" -v e="$CSS_END" '
    $0 == b { skip=1; next }
    $0 == e { skip=0; next }
    !skip { print }
  ' "$CSS_MAIN" > "$TMP_CSS"
  if grep -q '[^[:space:]]' "$TMP_CSS"; then
    mv "$TMP_CSS" "$CSS_MAIN"
  else
    rm -f "$CSS_MAIN"
  fi
fi

USER_JS="$PROFILE/user.js"
BEGIN_MARK="// BEGIN omarchy-firefox-userchrome"
END_MARK="// END omarchy-firefox-userchrome"
if [[ -f "$USER_JS" ]]; then
  TMP_JS="$TMP_DIR/user.js"
  awk -v b="$BEGIN_MARK" -v e="$END_MARK" '
    $0 == b { skip=1; next }
    $0 == e { skip=0; next }
    !skip { print }
  ' "$USER_JS" > "$TMP_JS"
  if grep -q '[^[:space:]]' "$TMP_JS"; then
    mv "$TMP_JS" "$USER_JS"
  else
    rm -f "$USER_JS"
  fi
fi

if [[ "$REMOVE_HOOKS" == "true" ]]; then
  for hook in theme-set font-set; do
    rm -f "${HOME}/.config/omarchy/hooks/${hook}.d/omarchy-firefox-userchrome"
  done
fi

echo "Uninstalled omarchy-firefox-userchrome from: $PROFILE"
echo "Restart Firefox to apply."
