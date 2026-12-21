# Pip Boy — Omarchy Theme

An [Omarchy](https://omarchy.org/) theme inspired by the Fallout Pip-Boy CRT display, with switchable **Phosphor Green**, **New Vegas Amber**, and **Vault-Tec Blue** color modes, matching CRT wallpapers, and a Vault Boy thumbs-up `fastfetch` logo.

![Pip Boy Preview](preview.png)

## Features

- **Full-desktop theming via `colors.toml`** — Omarchy generates colors across all compatible applications (Ghostty, Kitty, Alacritty, Foot, Neovim, VS Code, Helix, btop, Hyprland, Omarchy shell/bar/dock, GTK/GNOME, Qt, Chromium, Obsidian, tmux, keyboard backlight, boot splash, and login screen).
- **Three switchable CRT display color modes**:
  - **Green (`green`)** — Classic Fallout 3 / Fallout 4 Pip-Boy phosphor green (`#061108` bg, `#6eff8c` fg, `#2eff66` accent)
  - **Amber (`amber`)** — Fallout: New Vegas Pip-Boy amber (`#120b03` bg, `#ffc766` fg, `#ffa324` accent)
  - **Blue (`blue`)** — Vault-Tec ice-blue CRT (`#040d16` bg, `#7ce3ff` fg, `#2ec4ff` accent)
- **Twelve Fallout / Pip-Boy wallpapers** (`1-pipboy-thumbs-up.jpg`, `2-robco-terminal.jpg`, `3-pipboy-crt-screen.jpg`, `4-vault-boy-neon.jpg`, `5-please-stand-by.jpg`, `6-vault-boy-initiating.jpg`, `7-power-armor-dark.jpg`, `8-vault-111-door.jpg`, `9-nuka-cola-quantum.jpg`, `10-vault-111-boy.jpg`, `11-power-armor-rig.jpg`, `12-ncr-ranger.jpg`) with pre-tinted `green`, `amber`, and `blue` CRT variants in `backgrounds-variants/` (color-matched for CRT/monochrome/glowing pieces, authentic full-color for scenic Fallout artwork).
- **Vault Boy thumbs-up `fastfetch` logo (`about.txt`)** + `hooks/pip-boy-branding` `theme-set` hook that installs the logo, recolors it to match your active Pip-Boy color, and restores your previous logo/config when switching to another theme.
- **Pip-Boy CRT screensaver (`screensaver.txt`)** — RobCo Industries / Pip-Boy 3000 Mk IV standby screen with Vault Boy thumbs-up art for Omarchy's built-in animated `omarchy-launch-screensaver` (`ttfx`) overlay, automatically activated while Pip-Boy is selected and cleanly restored when switching away.
- **Color switcher (`pip-boy-color`) & Omarchy Menu integration** — Switch colors from the Omarchy menu (**Appearance → Pip-Boy Color**) or the terminal, or preview the screensaver directly.

## Install

### Option 1: Install script (recommended)

```bash
git clone https://github.com/linuxg33k76/omarchy-pip-boy-theme.git ~/code/omarchy-pip-boy-theme
cd ~/code/omarchy-pip-boy-theme
./install.sh
```

Options:

```bash
./install.sh --no-apply    # Install theme, hook, switcher, and logo without applying now
./install.sh --logo-only   # Install only the fastfetch about.txt logo
```

To uninstall and restore your previous `fastfetch` logo and config:

```bash
./uninstall.sh             # or --keep-theme
```

### Option 2: `omarchy theme install`

```bash
omarchy theme install https://github.com/linuxg33k76/omarchy-pip-boy-theme.git
omarchy hook install theme-set ~/.config/omarchy/themes/pip-boy/hooks/pip-boy-branding
omarchy theme set "Pip Boy"
```

## Switching Colors (Green / Amber / Blue)

- **Omarchy Menu**: Open menu → **Appearance → Pip-Boy Color** (or `omarchy menu summon appearance.pip-boy-color`)
- **Interactive picker**: `pip-boy-color` (or `pip-boy-color menu`)
- **CLI / Keybinding**:
  ```bash
  pip-boy-color set green
  pip-boy-color set amber
  pip-boy-color set blue
  pip-boy-color cycle        # green -> amber -> blue -> green
  pip-boy-color get          # print active color
  ```
