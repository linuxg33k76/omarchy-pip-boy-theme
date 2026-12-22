#!/bin/bash
# Install the "Pip Boy" Omarchy theme, Vault Boy fastfetch logo, branding hook,
# Pip-Boy screensaver, color switcher CLI, radioactive menu bar plugin, and
# Pip-Boy 3000 MK IV Dynamic Island plugin.
#
# Usage: ./install.sh [--no-apply] [--logo-only]
#
#   --no-apply   Install the theme, plugin, and branding without applying now.
#   --logo-only  Install only the fastfetch about.txt logo.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"

DO_THEME=1
DO_APPLY=1
LOGO_ONLY=0

for arg in "$@"; do
  case "$arg" in
    --no-apply) DO_APPLY=0 ;;
    --logo-only) LOGO_ONLY=1 ;;
    -h|--help)
      sed -n '2,8p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

if (( LOGO_ONLY )); then
  DO_THEME=0
fi

THEME_NAME="pip-boy"
THEME_DEST="$HOME/.config/omarchy/themes/$THEME_NAME"
BRAND_DIR="$HOME/.config/omarchy/branding"
ABOUT_DEST="$BRAND_DIR/about.txt"
HOOK_SRC="$SCRIPT_DIR/hooks/pip-boy-branding"
HOOK_DIR="$HOME/.config/omarchy/hooks/theme-set.d"
BIN_SRC="$SCRIPT_DIR/bin/pip-boy-color"
BIN_DEST="$HOME/.local/bin/pip-boy-color"
PLUGIN_ID="io.github.linuxg33k76.pip-boy"
PLUGIN_SRC="$SCRIPT_DIR/plugins/$PLUGIN_ID"
PLUGIN_DEST="$HOME/.config/omarchy/plugins/$PLUGIN_ID"
ISLAND_ID="io.github.linuxg33k76.pipboy-island"
ISLAND_SRC="$SCRIPT_DIR/plugins/$ISLAND_ID"
ISLAND_DEST="$HOME/.config/omarchy/plugins/$ISLAND_ID"
MENU_EXT="$HOME/.config/omarchy/extensions/omarchy-menu.jsonc"

install_theme() {
  if [[ -L $THEME_DEST && "$(readlink -f "$THEME_DEST")" == "$(readlink -f "$SCRIPT_DIR")" ]]; then
    echo "==> Theme already linked at $THEME_DEST"
    return 0
  fi

  echo "==> Installing theme to $THEME_DEST"
  mkdir -p "$THEME_DEST"
  for entry in "$SCRIPT_DIR"/*; do
    local name
    name=$(basename -- "$entry")
    case "$name" in
      install.sh|uninstall.sh) continue ;;
    esac
    cp -a "$entry" "$THEME_DEST/"
  done
}

install_hook() {
  [[ -f $HOOK_SRC ]] || return 0
  echo "==> Installing theme-set branding hook"
  if command -v omarchy >/dev/null 2>&1; then
    omarchy hook install theme-set "$HOOK_SRC"
  else
    mkdir -p "$HOOK_DIR"
    cp -- "$HOOK_SRC" "$HOOK_DIR/pip-boy-branding"
    chmod 755 "$HOOK_DIR/pip-boy-branding"
  fi
}

install_color_switcher() {
  [[ -f $BIN_SRC ]] || return 0
  echo "==> Installing pip-boy-color CLI to $BIN_DEST"
  mkdir -p "$(dirname "$BIN_DEST")"
  cp -- "$BIN_SRC" "$BIN_DEST"
  chmod 755 "$BIN_DEST"
}

remove_legacy_menu_extension() {
  [[ -f $MENU_EXT ]] || return 0
  if ! grep -q '"appearance\.pip-boy-color' "$MENU_EXT"; then
    return 0
  fi
  echo "==> Removing legacy Pip-Boy Color entries from Omarchy menu"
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
}

install_plugin() {
  [[ -d $PLUGIN_SRC ]] || return 0
  echo "==> Installing Pip-Boy bar widget plugin ($PLUGIN_ID)"
  mkdir -p "$PLUGIN_DEST"
  cp -a "$PLUGIN_SRC/." "$PLUGIN_DEST/"

  if command -v omarchy-shell >/dev/null 2>&1; then
    omarchy-shell -q shell rescanPlugins >/dev/null 2>&1 || true
  fi

  if command -v omarchy >/dev/null 2>&1; then
    if ! omarchy bar put "$PLUGIN_ID" --section right >/dev/null 2>&1; then
      echo "!! Could not place $PLUGIN_ID on the bar automatically; run:" >&2
      echo "   omarchy bar put $PLUGIN_ID --section right" >&2
    fi
  fi
}

install_island_plugin() {
  [[ -d $ISLAND_SRC ]] || return 0
  echo "==> Installing Pip-Boy Island plugin ($ISLAND_ID)"
  rm -rf "$ISLAND_DEST"
  mkdir -p "$ISLAND_DEST"
  cp -a "$ISLAND_SRC/." "$ISLAND_DEST/"

  if command -v omarchy-shell >/dev/null 2>&1; then
    omarchy-shell -q shell rescanPlugins >/dev/null 2>&1 || true
  fi

  if command -v omarchy >/dev/null 2>&1; then
    if ! omarchy bar put "$ISLAND_ID" --section centerBegin >/dev/null 2>&1; then
      echo "!! Could not place $ISLAND_ID on the bar automatically; run:" >&2
      echo "   omarchy bar put $ISLAND_ID --section centerBegin" >&2
    fi
  fi
}

install_fastfetch_logo() {
  echo "==> Installing Vault Boy fastfetch about.txt logo"
  mkdir -p "$BRAND_DIR"
  if [[ -e $ABOUT_DEST || -L $ABOUT_DEST ]]; then
    if ! cmp -s "$SCRIPT_DIR/about.txt" "$ABOUT_DEST" 2>/dev/null; then
      cp -a "$ABOUT_DEST" "$ABOUT_DEST.bak.$(date +%s)"
      if (( DO_THEME )) && [[ ! -e $BRAND_DIR/about.txt.pre-pip-boy && ! -L $BRAND_DIR/about.txt.pre-pip-boy ]]; then
        mv "$ABOUT_DEST" "$BRAND_DIR/about.txt.pre-pip-boy"
      fi
    fi
  fi
  cp "$SCRIPT_DIR/about.txt" "$ABOUT_DEST"
}

if (( DO_THEME )); then
  install_theme
  install_hook
  install_color_switcher
  remove_legacy_menu_extension
  install_plugin
  install_island_plugin
fi

install_fastfetch_logo

if (( DO_THEME && DO_APPLY )); then
  if command -v omarchy >/dev/null 2>&1; then
    echo "==> Applying theme"
    omarchy theme set "Pip Boy"
  elif command -v omarchy-theme-set >/dev/null 2>&1; then
    echo "==> Applying theme"
    omarchy-theme-set pip-boy
  else
    echo "!! 'omarchy' not found; skipping apply. Run 'omarchy theme set \"Pip Boy\"' yourself." >&2
  fi
fi

echo
echo "Done. Click the radioactive icon in your bar (or run 'pip-boy-color [green|amber|blue|menu]')."
