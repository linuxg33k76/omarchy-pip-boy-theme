#!/bin/bash
# Install the "Pip Boy" Omarchy theme, Vault Boy fastfetch logo, branding hook,
# and green/amber/blue color switcher (CLI + Omarchy menu).
#
# Usage: ./install.sh [--no-apply] [--logo-only]
#
#   --no-apply   Install the theme, switcher, and branding without applying now.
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

install_menu_extension() {
  echo "==> Registering Pip-Boy Color in Omarchy Appearance menu"
  mkdir -p "$(dirname "$MENU_EXT")"
  if [[ ! -f $MENU_EXT ]]; then
    printf '{\n}\n' >"$MENU_EXT"
  fi

  python3 - "$MENU_EXT" <<'PY'
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()

if '"appearance.pip-boy-color"' in text:
    raise SystemExit(0)

snippet = """  "appearance.pip-boy-color": {"icon":"󰌪","label":"Pip-Boy Color","aliases":["pip-boy","pipboy","pip-boy-color"],"description":"Switch Pip-Boy CRT display between Green, Amber, and Blue"},
  "appearance.pip-boy-color.green": {"icon":"󰝤","label":"Phosphor Green","description":"Classic Fallout Pip-Boy green CRT","checked":"[[ $(pip-boy-color get) == 'green' ]]","action":"pip-boy-color set green"},
  "appearance.pip-boy-color.amber": {"icon":"󰝤","label":"New Vegas Amber","description":"Fallout New Vegas amber CRT","checked":"[[ $(pip-boy-color get) == 'amber' ]]","action":"pip-boy-color set amber"},
  "appearance.pip-boy-color.blue": {"icon":"󰝤","label":"Vault-Tec Blue","description":"Vault-Tec ice-blue CRT","checked":"[[ $(pip-boy-color get) == 'blue' ]]","action":"pip-boy-color set blue"},
  "appearance.pip-boy-color.screensaver": {"icon":"󱄄","label":"Preview Screensaver","description":"Launch the Pip-Boy CRT screensaver now","action":"omarchy-launch-screensaver force"},
"""

idx = text.rfind("}")
if idx < 0:
    raise SystemExit("Invalid omarchy-menu.jsonc (missing closing brace)")

updated = text[:idx] + snippet + text[idx:]
path.write_text(updated)
PY

  if command -v omarchy >/dev/null 2>&1; then
    omarchy menu refresh >/dev/null 2>&1 || true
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
  install_menu_extension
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
echo "Done. Switch Pip-Boy display colors anytime with: pip-boy-color [green|amber|blue|menu]"
