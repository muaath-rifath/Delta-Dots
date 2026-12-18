<p align="center">
  <img src="assets/delta-dots/delta-dots-logo.svg" width="160" alt="Delta Dots" />
</p>

# Delta Dots

Delta Dots is a modified version of [Ambxst](https://github.com/Axenide/Ambxst), a Wayland desktop shell built with [Quickshell](https://quickshell.org/). This fork focuses on everyday controls in Hyprland and includes a matching SDDM login theme.

Modified on 18 December 2026 by [muaath-rifath](https://github.com/muaath-rifath) from [Ambxst 9abcbbe8](https://github.com/Axenide/Ambxst/tree/9abcbbe890a9812ecd35bc4861deca12bee8bf5d).

## What changed

- **Bluetooth and Wi-Fi** — Open either menu from the bar to pair a device, switch networks, or check connection status.
- **Desktop controls** — Adjust volume, microphone input, and brightness from the bar. Keep the screen awake independently of sleep inhibition.
- **Workspace overview** — Browse workspaces using live window thumbnails.
- **Assistant sidebar** — Work with OpenCode sessions, commands, and file diffs alongside the desktop.
- **Visuals** — The launcher, settings, and notification panel use the Delta Dots manta ray. The optional SDDM theme follows the desktop wallpaper and color palette.

## Run this checkout

If you already run Ambxst, back up `~/.config/ambxst/` and stop the existing shell before starting Delta Dots. The two versions share settings, saved state, and the `ambxst` command name.

From the repository root, in a Hyprland session with Quickshell and the Ambxst dependencies installed, run:

```sh
./cli.sh
```

The shell uses `axctl` for compositor integration. Wi-Fi controls use NetworkManager and `nmcli`. Bluetooth pairing requires BlueZ and Python with PyGObject. See the [upstream setup guide](https://github.com/Axenide/Ambxst#readme) for the broader dependency list.

The root [install.sh](install.sh) still fetches upstream Ambxst. Use the local launcher above to run this fork. If you use an existing `ambxst` wrapper for keyboard shortcuts, make sure it points to this checkout’s `cli.sh`.

## Optional SDDM theme

The [bundled theme](extra/sddm-theme/) includes the login screen, fonts, background, and a wallpaper and palette sync helper. Preview it from the repository root with a Qt 5 SDDM greeter that provides QtGraphicalEffects:

```sh
sddm-greeter --test-mode --theme "$PWD/extra/sddm-theme"
```

Review the [theme installer](extra/sddm-theme/install.sh) before running it. It changes the system SDDM theme, writes an X11 touchpad configuration, and gives the installing user ownership of the theme directory.

```sh
sudo ./extra/sddm-theme/install.sh
```

After installation, run `~/.local/bin/ambxst-sddm-sync` to refresh the login screen from your current wallpaper and colors. The installed theme keeps the ID `ambxst` for compatibility.

## Credits

[Adriano Tisera (Axenide)](https://github.com/Axenide) and the [Ambxst contributors](https://github.com/Axenide/Ambxst/graphs/contributors) created the original shell, including its dashboard, notch, configuration system, and theming foundation. Delta Dots is an independent fork. Thanks also to [outfoxxed](https://outfoxxed.me/) and the Quickshell contributors for the framework that powers both projects.

## License

Delta Dots uses the same [GNU Affero General Public License, version 3](LICENSE) as Ambxst. The original Ambxst logo and icon are excluded from this distribution and retain their [CC BY-NC 4.0 license](assets/ambxst/LICENSE) and [trademark notice](assets/ambxst/TRADEMARK.md).
