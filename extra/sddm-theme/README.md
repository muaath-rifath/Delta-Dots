# Ambxst SDDM Theme

An SDDM theme designed to match the visual language of the [Ambxst](https://github.com/Axenide/Ambxst) Quickshell Wayland environment.

![Default background](assets/background.jpg)

## Features

- **Ambxst Center Staggered Clock**: Staggered typography layout for hours, minutes, and AM/PM in League Gothic font, accompanied by a clean localized date indicator.
- **Pill Login Capsule**: Pill-shaped bottom login bar mirroring the Ambxst lockscreen (`LockScreen.qml`):
  - User avatar with fallback Phosphor icon.
  - Multi-user dropdown support.
  - Inner password field with user/spinner indicator.
  - Password reveal toggle.
  - Signature Ambxst shake animation on failed authentication.
- **Session Selector**: Wayland session switcher (Hyprland, Niri, Sway, etc.) in the top-left corner.
- **Power Menu**: Top-right capsule menu offering Sleep, Restart, and Shut Down actions.
- **Dynamic Theming**: Color tokens synced with Ambxst's Matugen color palette (`#0a0e0c` dark background, `#8cd5b4` primary, `#0f1512` surface).
- **Curved Inner Screen Corners**: Recreates Ambxst's screen corners overlay at the screen edges.
- **Bundled Fonts**: Includes `LeagueGothic.ttf` and `Phosphor-Bold.ttf` so it renders pixel-perfect without external font dependencies.

## Installation

Run the installation script:

```bash
cd ~/Delta-Dots/extra/sddm-theme
sudo ./install.sh
```

## Previewing

You can test and preview the theme anytime without logging out:

```bash
sddm-greeter --test-mode --theme ~/Delta-Dots/extra/sddm-theme
```

## Configuration

Adjust settings in `theme.conf`:
- `Background`: Path to the wallpaper image.
- `Blur`: Enable/disable background blur (`true` / `false`).
- `BlurRadius`: Blur intensity.
- `DimOpacity`: Background dimming level.
- `Clock12Hour`: Toggle 12-hour or 24-hour format.
- `DateFormat`: Custom date format.
- Colors: Custom hex colors for primary, surface, text, and error states.
