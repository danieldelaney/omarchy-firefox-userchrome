#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WITH_BAREFOX=false
URLS=()

while (( $# > 0 )); do
  case "$1" in
    --with-barefox)
      WITH_BAREFOX=true
      shift
      ;;
    *)
      URLS+=("$1")
      shift
      ;;
  esac
done

(( ${#URLS[@]} > 0 )) || URLS=("https://omarchy.org" "https://example.com")

mkdir -p "$DIR/profile"
"$DIR/install.sh" --no-hooks "$DIR/profile"

if [[ "$WITH_BAREFOX" == "true" && -x "$DIR/../barefox/install.sh" ]]; then
  "$DIR/../barefox/install.sh" "$DIR/profile"
elif [[ -x "$DIR/../barefox/uninstall.sh" ]]; then
  "$DIR/../barefox/uninstall.sh" "$DIR/profile" >/dev/null 2>&1 || true
fi

exec firefox --no-remote --profile "$DIR/profile" "${URLS[@]}"
