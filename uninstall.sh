#!/bin/bash
# Remove the "Pip Boy" Omarchy theme, branding hook, bar plugin, color switcher, and logo.
#
# Usage: ./uninstall.sh [--keep-theme]
set -euo pipefail

KEEP_THEME=0

for arg in "$@"; do
  case "$arg" in
    --keep-theme) KEEP_THEME=1 ;;
    -h|--help)
      sed -n '2,4p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

THEME_NAME="pip-boy"
THEME_DEST="$HOME/.config/omarchy/themes/$THEME_NAME"
BRAND_DIR="$HOME/.config/omarchy/branding"
ABOUT_DEST="$BRAND_DIR/about.txt"
PRE_BACKUP="$BRAND_DIR/about.txt.pre-pip-boy"
SCREENSAVER_DEST="$BRAND_DIR/screensaver.txt"
SCREENSAVER_BACKUP="$BRAND_DIR/screensaver.txt.pre-pip-boy"
HOOK_PATH="$HOME/.config/omarchy/hooks/theme-set.d/pip-boy-branding"
BIN_PATH="$HOME/.local/bin/pip-boy-color"
PLUGIN_ID="io.github.linuxg33k76.pip-boy"
PLUGIN_DEST="$HOME/.config/omarchy/plugins/$PLUGIN_ID"
ISLAND_ID="io.github.linuxg33k76.pipboy-island"
ISLAND_DEST="$HOME/.config/omarchy/plugins/$ISLAND_ID"
MENU_EXT="$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"
BACKUP_DIR="$HOME/.local/state/omarchy/pip-boy-branding"
FF_CONFIG="$HOME/.config/fastfetch/config.jsonc"
VERSE_WATCH_UNIT="omarchy-verse-watch.service"

echo "==> Removing theme-set branding hook, color switcher, and bar plugins"
rm -f "$HOOK_PATH" "$BIN_PATH"
if command -v omarchy >/dev/null 2>&1; then
  omarchy plugin disable "$PLUGIN_ID" >/dev/null 2>&1 || true
  omarchy plugin disable "$ISLAND_ID" >/dev/null 2>&1 || true
fi
rm -rf "$PLUGIN_DEST" "$ISLAND_DEST"
if command -v omarchy-shell >/dev/null 2>&1; then
  omarchy-shell -q shell rescanPlugins >/dev/null 2>&1 || true
fi

if [[ -f $MENU_EXT ]]; then
  echo "==> Removing Pip-Boy Color entries from Omarchy menu"
  python3 - "$MENU_EXT" <<'PY'
import pathlib
import re
import sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()
text = re.sub(r'^[ \t]*"appearance\.pip-boy-color(?:\.[a-z]+)?":[^\n]*\n?', '', text, flags=re.MULTILINE)
path.write_text(text)
PY
  if command -v omarchy >/dev/null 2>&1; then
    omarchy menu refresh >/dev/null 2>&1 || true
  fi
fi

echo "==> Restoring fastfetch about.txt, screensaver, and config"
if [[ -e $PRE_BACKUP || -L $PRE_BACKUP ]]; then
  rm -f "$ABOUT_DEST"
  mv "$PRE_BACKUP" "$ABOUT_DEST"
else
  latest=$(ls -t "$ABOUT_DEST".bak.* 2>/dev/null | head -1) || true
  if [[ -n ${latest:-} ]]; then
    mv "$latest" "$ABOUT_DEST"
    echo "   restored $ABOUT_DEST from $(basename -- "$latest")"
  fi
fi

if [[ -e $SCREENSAVER_BACKUP || -L $SCREENSAVER_BACKUP ]]; then
  rm -f "$SCREENSAVER_DEST"
  mv "$SCREENSAVER_BACKUP" "$SCREENSAVER_DEST"
fi
if [[ -f $BACKUP_DIR/verse-watch-enabled ]]; then
  if command -v systemctl >/dev/null 2>&1 && [[ -f $HOME/.config/systemd/user/$VERSE_WATCH_UNIT ]]; then
    systemctl --user enable --now "$VERSE_WATCH_UNIT" >/dev/null 2>&1 || true
  fi
  rm -f "$BACKUP_DIR/verse-watch-enabled"
fi

if [[ -f $BACKUP_DIR/fastfetch-created ]]; then
  rm -f "$FF_CONFIG" "$BACKUP_DIR/fastfetch-created"
elif [[ -f $BACKUP_DIR/fastfetch.config.jsonc ]]; then
  mv "$BACKUP_DIR/fastfetch.config.jsonc" "$FF_CONFIG"
fi
rmdir "$BACKUP_DIR" 2>/dev/null || true

if (( ! KEEP_THEME )); then
  current=""
  if [[ -f $HOME/.local/state/omarchy/current/theme.name ]]; then
    current=$(<"$HOME/.local/state/omarchy/current/theme.name")
  fi

  if [[ $current == "$THEME_NAME" ]]; then
    echo "!! Pip Boy is your active theme — switch to another theme before" >&2
    echo "   removing it, e.g.: omarchy theme set <name>" >&2
  else
    echo "==> Removing theme from $THEME_DEST"
    rm -rf "$THEME_DEST"
  fi
fi

echo
echo "Done."
