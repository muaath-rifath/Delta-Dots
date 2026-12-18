#!/usr/bin/env python3
import os
import sys
import json
import re
import subprocess

def hex_clean(c):
    return c.lstrip('#').lower()

def to_rgb_triplet(hex_str):
    h = hex_clean(hex_str)
    return f"{int(h[0:2], 16)},{int(h[2:4], 16)},{int(h[4:6], 16)}"

def main():
    home = os.path.expanduser("~")
    colors_file = os.path.join(home, ".cache/ambxst/colors.json")
    if not os.path.exists(colors_file):
        print(f"Colors file not found: {colors_file}", file=sys.stderr)
        return

    with open(colors_file, "r") as f:
        colors = json.load(f)

    primary = hex_clean(colors.get("primary", "8cd5b4"))
    on_primary = hex_clean(colors.get("overPrimary", "003827"))
    primary_container = hex_clean(colors.get("primaryContainer", "005139"))
    on_primary_container = hex_clean(colors.get("overPrimaryContainer", "a7f2cf"))
    bg = hex_clean(colors.get("background", "0a0e0c"))
    fg = hex_clean(colors.get("overBackground", "dee4de"))
    surface = hex_clean(colors.get("surface", "0f1512"))
    surface_container = hex_clean(colors.get("surfaceContainer", "1b211e"))
    surface_bright = hex_clean(colors.get("surfaceBright", "353b37"))
    outline = hex_clean(colors.get("outline", "8a938d"))
    tertiary = hex_clean(colors.get("tertiary", "a6ccdf"))
    primary_rgb = to_rgb_triplet(primary)

    # 1. Update/Recolor Tela-circle-ambxst Icon Theme
    icon_theme_dir = os.path.join(home, ".local/share/icons/Tela-circle-ambxst")
    scalable_places = os.path.join(icon_theme_dir, "scalable/places")
    os.makedirs(scalable_places, exist_ok=True)

    index_theme = os.path.join(icon_theme_dir, "index.theme")
    index_content = """[Icon Theme]
Name=Delta Dots (Tela Circle)
Comment=Dynamic Delta Dots Icon Theme
Inherits=Tela-circle-green,Tela-circle-blue,breeze-dark,breeze,Adwaita,hicolor
Directories=scalable/places

[scalable/places]
Context=Places
Size=64
MinSize=16
MaxSize=512
Type=Scalable
"""
    with open(index_theme, "w") as f:
        f.write(index_content)

    src_places = os.path.join(home, ".local/share/icons/Tela-circle-blue/scalable/places")
    if os.path.exists(src_places):
        for fname in os.listdir(src_places):
            src_f = os.path.join(src_places, fname)
            dst_f = os.path.join(scalable_places, fname)
            if os.path.islink(src_f):
                target = os.readlink(src_f)
                if os.path.exists(dst_f) or os.path.islink(dst_f):
                    try:
                        os.remove(dst_f)
                    except OSError:
                        pass
                try:
                    os.symlink(target, dst_f)
                except OSError:
                    pass
            elif os.path.isfile(src_f) and fname.endswith(".svg"):
                try:
                    with open(src_f, "r", encoding="utf-8", errors="ignore") as fp:
                        content = fp.read()
                    recolored = content.replace("#5677fc", f"#{primary}").replace("#5294e2", f"#{primary}")
                    with open(dst_f, "w", encoding="utf-8") as fp:
                        fp.write(recolored)
                except Exception:
                    pass

    for alias in ["inode-directory.svg", "gnome-fs-directory.svg", "gtk-directory.svg"]:
        target_path = os.path.join(scalable_places, alias)
        if os.path.exists(target_path) or os.path.islink(target_path):
            try:
                os.remove(target_path)
            except OSError:
                pass
        try:
            os.symlink("folder.svg", target_path)
        except OSError:
            pass

    subprocess.run(["touch", icon_theme_dir], check=False)
    subprocess.run(["gtk-update-icon-cache", "-q", "-f", icon_theme_dir], check=False)

    # 2. Update Kvantum wallbash Theme
    kvantum_dir = os.path.join(home, ".config/Kvantum/wallbash")
    os.makedirs(kvantum_dir, exist_ok=True)
    dcol_svg = os.path.join(home, ".local/share/wallbash/theme/kvantum/kvantum.dcol")
    dcol_cfg = os.path.join(home, ".local/share/wallbash/theme/kvantum/kvconfig.dcol")

    replacements = {
        "<wallbash_pry1>": primary,
        "<wallbash_txt1>": fg,
        "<wallbash_1xa1>": bg,
        "<wallbash_1xa2>": surface,
        "<wallbash_1xa3>": surface_container,
        "<wallbash_1xa4>": surface_bright,
        "<wallbash_1xa9>": fg,
        "<wallbash_2xa8>": outline,
        "<wallbash_4xa6>": primary_container,
        "<wallbash_4xa7>": primary_container,
        "<wallbash_4xa8>": outline,
        "<wallbash_4xa9>": surface_container,
    }

    if os.path.exists(dcol_svg):
        with open(dcol_svg, "r", encoding="utf-8", errors="ignore") as fp:
            lines = fp.readlines()
        if lines and lines[0].startswith("$"):
            lines = lines[1:]
        svg_text = "".join(lines)
        
        # Ensure window-normal elements use dark background instead of primary
        def fix_window_normal(m):
            return m.group(0).replace('<wallbash_pry1>', '<wallbash_1xa1>')
        svg_text = re.sub(r'(<rect id="window-normal".*?>|<g id="window-normal-.*?>(?:(?!</g>).)*?</g>)', fix_window_normal, svg_text, flags=re.DOTALL)
        
        for k, v in replacements.items():
            svg_text = svg_text.replace(k, v)

        # Ensure all itemview-toggled and menuitem-normal elements use primary_container
        svg_text = re.sub(r'(id=\"itemview-toggled[^\"]*\"[^>]*style=\"[^\"]*fill:)[^;\"]+', rf'\g<1>#{primary_container}', svg_text)
        svg_text = re.sub(r'(<g id=\"itemview-toggled[^\"]*\"[^>]*>\s*<rect style=\"fill:)[^;\"]+', rf'\g<1>#{primary_container}', svg_text)
        svg_text = re.sub(r'(id=\"menuitem-normal[^\"]*\"[^>]*style=\"[^\"]*fill:)[^;\"]+', rf'\g<1>#{primary_container}', svg_text)

        # Smooth rounded corners for itemview highlight (4-5px radius)
        corners = {
            'itemview-toggled-topleft': 'm 194,556 v 4 h -4 c 0,-2.2 1.8,-4 4,-4 z',
            'itemview-toggled-topright': 'm 240,556 c 2.2,0 4,1.8 4,4 h -4 z',
            'itemview-toggled-bottomleft': 'm 190,600 h 4 v 4 c -2.2,0 -4,-1.8 -4,-4 z',
            'itemview-toggled-bottomright': 'm 240,600 h 4 c 0,2.2 -1.8,4 -4,4 z',
            'itemview-pressed-topleft': 'm 194,556 v 4 h -4 c 0,-2.2 1.8,-4 4,-4 z',
            'itemview-pressed-topright': 'm 240,556 c 2.2,0 4,1.8 4,4 h -4 z',
            'itemview-pressed-bottomleft': 'm 190,600 h 4 v 4 c -2.2,0 -4,-1.8 -4,-4 z',
            'itemview-pressed-bottomright': 'm 240,600 h 4 c 0,2.2 -1.8,4 -4,4 z',
        }
        for cid, path_d in corners.items():
            svg_text = re.sub(rf'(<path\s+id=\"{cid}\"[^>]*d=\")[^\"]+(\")', rf'\g<1>{path_d}\g<2>', svg_text)

        with open(os.path.join(kvantum_dir, "wallbash.svg"), "w", encoding="utf-8") as fp:
            fp.write(svg_text)

    if os.path.exists(dcol_cfg):
        with open(dcol_cfg, "r", encoding="utf-8", errors="ignore") as fp:
            lines = fp.readlines()
        if lines and lines[0].startswith("$"):
            lines = lines[1:]
        cfg_text = "".join(lines)
        for k, v in replacements.items():
            cfg_text = cfg_text.replace(k, v)
        
        # Fix dark mode colors in Kvantum
        cfg_text = cfg_text.replace(f"window.color=#{primary}", f"window.color=#{bg}")
        cfg_text = cfg_text.replace(f"highlight.color=#{outline}", f"highlight.color=#{primary_container}")
        cfg_text = cfg_text.replace(f"inactive.highlight.color=#{outline}", f"inactive.highlight.color=#{primary_container}")
        cfg_text = re.sub(r'highlight\.color=.*', f'highlight.color=#{primary_container}', cfg_text)
        cfg_text = re.sub(r'inactive\.highlight\.color=.*', f'inactive.highlight.color=#{primary_container}', cfg_text)
        cfg_text = re.sub(r'highlight\.text\.color=.*', f'highlight.text.color=#{fg}', cfg_text)
        cfg_text = re.sub(r'inactive\.highlight\.text\.color=.*', f'inactive.highlight.text.color=#{fg}', cfg_text)
        
        # High contrast highlighted text & rounded corners for items
        new_itemview = f"""[ItemView]
inherits=PanelButtonCommand
frame.element=itemview
interior.element=itemview
frame=true
interior=true
frame.top=4
frame.bottom=4
frame.left=4
frame.right=4
text.margin.left=4
text.margin.right=4
text.iconspacing=3
text.normal.color=#{fg}
text.focus.color=#{fg}
text.toggle.color=#{fg}
text.press.color=#{fg}
text.toggle.inactive.color=#{fg}"""
        cfg_text = re.sub(r'\[ItemView\][^\[]*', new_itemview + '\n\n', cfg_text)

        # High contrast menu and menu item text
        new_menu = f"""[Menu]
frame.element=menu
interior.element=menu
inherits=PanelButtonCommand
text.normal.color=#{fg}
text.press.color=#{fg}
text.toggle.color=#{fg}
text.focus.color=#{fg}
text.bold=false
frame.top=3
frame.bottom=3
frame.left=3
frame.right=3"""
        cfg_text = re.sub(r'\[Menu\][^\[]*', new_menu + '\n\n', cfg_text)

        new_menuitem = f"""[MenuItem]
inherits=PanelButtonCommand
interior.element=menuitem
indicator.size=8
text.normal.color=#{fg}
text.focus.color=#{fg}
text.press.color=#{fg}
text.margin.top=2
text.margin.bottom=2
text.margin.left=15
text.margin.right=5"""
        cfg_text = re.sub(r'\[MenuItem\][^\[]*', new_menuitem + '\n\n', cfg_text)

        new_menubar = f"""[MenuBar]
inherits=PanelButtonCommand
frame.element=menubar
interior.element=menubar
frame.bottom=0
text.normal.color=#{fg}
frame.expansion=0
text.bold=false"""
        cfg_text = re.sub(r'\[MenuBar\][^\[]*', new_menubar + '\n\n', cfg_text)

        new_menubaritem = f"""[MenuBarItem]
inherits=PanelButtonCommand
interior.element=menubaritem
frame=false
text.normal.color=#{fg}
text.focus.color=#{fg}
text.margin.top=3
text.margin.bottom=3
text.margin.left=5
text.margin.right=5"""
        cfg_text = re.sub(r'\[MenuBarItem\][^\[]*', new_menubaritem + '\n\n', cfg_text)

        new_panelbutton = f"""[PanelButtonCommand]
inherits=PanelButtonCommand
interior.element=button
frame.element=button
text.normal.color=#{fg}
text.focus.color=#{fg}
text.press.color=#{fg}
text.toggle.color=#{fg}"""
        cfg_text = re.sub(r'\[PanelButtonCommand\][^\[]*', new_panelbutton + '\n\n', cfg_text)
        
        with open(os.path.join(kvantum_dir, "wallbash.kvconfig"), "w", encoding="utf-8") as fp:
            fp.write(cfg_text)

    # Ensure Kvantum uses wallbash theme
    kvantum_conf = os.path.join(home, ".config/Kvantum/kvantum.kvconfig")
    with open(kvantum_conf, "w") as fp:
        fp.write("[General]\ntheme=wallbash\n")

    # 3. Update qt6ct & qt5ct Color Schemes & Configs
    qt6_color_dir = os.path.join(home, ".config/qt6ct/colors")
    qt5_color_dir = os.path.join(home, ".config/qt5ct/colors")
    os.makedirs(qt6_color_dir, exist_ok=True)
    os.makedirs(qt5_color_dir, exist_ok=True)

    qt_scheme_content = f"""[ColorScheme]
active_colors=#ff{fg}, #ff{surface}, #ff{surface_bright}, #ff{surface}, #ff{bg}, #ff{surface}, #ff{fg}, #ffffffff, #ff{fg}, #ff{bg}, #ff{bg}, #ff000000, #ff{primary_container}, #ff{fg}, #ff{tertiary}, #ff{tertiary}, #ff{surface_container}, #ff{fg}, #ff{surface_container}, #ff{fg}, #80{outline}
disabled_colors=#ff{outline}, #ff{surface}, #ff{surface_bright}, #ff{surface}, #ff{bg}, #ff{surface}, #ff{outline}, #ffffffff, #ff{outline}, #ff{bg}, #ff{bg}, #ff000000, #ff{primary_container}, #ff{outline}, #ff{tertiary}, #ff{tertiary}, #ff{surface_container}, #ff{outline}, #ff{surface_container}, #ff{outline}, #80{outline}
inactive_colors=#ff{fg}, #ff{surface}, #ff{surface_bright}, #ff{surface}, #ff{bg}, #ff{surface}, #ff{fg}, #ffffffff, #ff{fg}, #ff{bg}, #ff{bg}, #ff000000, #ff{primary_container}, #ff{fg}, #ff{tertiary}, #ff{tertiary}, #ff{surface_container}, #ff{fg}, #ff{surface_container}, #ff{fg}, #80{outline}
"""
    with open(os.path.join(qt6_color_dir, "ambxst.conf"), "w") as fp:
        fp.write(qt_scheme_content)
    with open(os.path.join(qt5_color_dir, "ambxst.conf"), "w") as fp:
        fp.write(qt_scheme_content)

    # Stylesheet for Dolphin and Qt menus with rounded corners
    qss_dir = os.path.join(home, ".config/qt6ct/qss")
    os.makedirs(qss_dir, exist_ok=True)
    qss_file = os.path.join(qss_dir, "dolphin.qss")
    with open(qss_file, "w") as fp:
        fp.write(f"""DolphinStatusBar, DolphinStatusBar * {{
    background-color: #{surface_container};
    color: #{fg};
    border: 1px solid #{outline};
    border-radius: 6px;
}}

/* Sidebar Places margins & rounded highlight */
KFilePlacesView {{
    margin-left: 8px;
    margin-right: 8px;
    border-radius: 5px;
    selection-background-color: #{primary_container};
    selection-color: #{fg};
    color: #{fg};
}}

KFilePlacesView::item {{
    border-radius: 5px;
    color: #{fg};
}}

KFilePlacesView::item:selected {{
    background-color: #{primary_container};
    color: #{fg};
    border-radius: 5px;
}}

/* Main folder view and item views */
QAbstractItemView {{
    selection-background-color: #{primary_container};
    selection-color: #{fg};
    color: #{fg};
}}

QAbstractItemView::item {{
    border-radius: 5px;
    color: #{fg};
}}

QAbstractItemView::item:selected {{
    background-color: #{primary_container};
    color: #{fg};
    border-radius: 5px;
}}

/* Menus (including right-click context menus) */
QMenu {{
    background-color: #{surface};
    color: #{fg};
    border: 1px solid #{surface_bright};
    border-radius: 8px;
    padding: 4px;
}}

QMenu::item {{
    background-color: transparent;
    color: #{fg};
    border-radius: 5px;
    padding: 5px 24px 5px 10px;
    margin: 1px 2px;
}}

QMenu::item:selected {{
    background-color: #{primary_container};
    color: #{fg};
}}

QMenu::item:disabled {{
    color: #{outline};
    background-color: transparent;
}}

QMenu::separator {{
    height: 1px;
    background-color: #{surface_bright};
    margin: 4px 6px;
}}

QMenu::icon {{
    padding-left: 4px;
}}
""")

    def update_qtct_conf(conf_path, is_qt6=True):
        os.makedirs(os.path.dirname(conf_path), exist_ok=True)
        conf_content = f"""[Appearance]
color_scheme_path={home}/.config/{'qt6ct' if is_qt6 else 'qt5ct'}/colors/ambxst.conf
custom_palette=true
icon_theme=Tela-circle-ambxst
standard_dialogs=default
style=kvantum

[Fonts]
fixed="CaskaydiaCove Nerd Font Mono,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0"
general="Cantarell,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0"

[Interface]
activate_item_on_single_click=1
buttonbox_layout=0
cursor_flash_time=1000
dialog_buttons_have_icons=0
double_click_interval=400
gui_effects=General, AnimateMenu, AnimateCombo, AnimateTooltip, AnimateToolBox
keyboard_scheme=2
menus_have_icons=true
show_shortcuts_in_context_menus=true
stylesheets={home}/.config/qt6ct/qss/dolphin.qss
toolbutton_style=4
underline_shortcut=2
wheel_scroll_lines=4

[Troubleshooting]
force_raster_widgets=1
ignored_applications=@Invalid()
"""
        with open(conf_path, "w") as fp:
            fp.write(conf_content)

    update_qtct_conf(os.path.join(home, ".config/qt6ct/qt6ct.conf"), is_qt6=True)
    update_qtct_conf(os.path.join(home, ".config/qt5ct/qt5ct.conf"), is_qt6=False)

    # 4. Update GTK settings.ini
    theme_file = os.path.join(home, ".config/ambxst/config/theme.json")
    is_light = False
    if os.path.exists(theme_file):
        try:
            with open(theme_file, "r") as tf:
                is_light = json.load(tf).get("lightMode", False)
        except Exception:
            pass

    gtk_theme = "adw-gtk3" if is_light else "adw-gtk3-dark"
    color_scheme = "prefer-light" if is_light else "prefer-dark"
    prefer_dark_val = "0" if is_light else "1"

    for gtk_v in ["gtk-3.0", "gtk-4.0"]:
        gtk_dir = os.path.join(home, ".config", gtk_v)
        os.makedirs(gtk_dir, exist_ok=True)
        ini_file = os.path.join(gtk_dir, "settings.ini")
        with open(ini_file, "w") as fp:
            fp.write(f"""[Settings]
gtk-theme-name={gtk_theme}
gtk-icon-theme-name=Tela-circle-ambxst
gtk-application-prefer-dark-theme={prefer_dark_val}
""")

    # 5. Update kdeglobals (Selection, Menu, Window, View)
    kde_globals = os.path.join(home, ".config/kdeglobals")
    if os.path.exists(kde_globals):
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Selection", "--key", "BackgroundNormal", f"#{primary_container}"], check=False)
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Selection", "--key", "BackgroundAlternate", f"#{primary_container}"], check=False)
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Selection", "--key", "ForegroundNormal", f"#{fg}"], check=False)
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Selection", "--key", "ForegroundActive", f"#{fg}"], check=False)
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Selection", "--key", "ForegroundNeutral", f"#{fg}"], check=False)
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Selection", "--key", "ForegroundInactive", f"#{fg}"], check=False)

        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Menu", "--key", "BackgroundNormal", f"#{surface}"], check=False)
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Menu", "--key", "BackgroundAlternate", f"#{surface}"], check=False)
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Menu", "--key", "ForegroundNormal", f"#{fg}"], check=False)
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Menu", "--key", "ForegroundActive", f"#{fg}"], check=False)
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Menu", "--key", "ForegroundNeutral", f"#{fg}"], check=False)
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "Colors:Menu", "--key", "ForegroundInactive", f"#{fg}"], check=False)

        for group in ["Colors:View", "Colors:Window", "Colors:Button", "Colors:Header", "Colors:Header][Inactive", "Colors:Tooltip", "Colors:Complementary"]:
            subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", group, "--key", "ForegroundNormal", f"#{fg}"], check=False)
            subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", group, "--key", "ForegroundActive", f"#{fg}"], check=False)
            subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", group, "--key", "ForegroundNeutral", f"#{fg}"], check=False)
            subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", group, "--key", "ForegroundInactive", f"#{fg}"], check=False)

        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "ColorEffects:Inactive", "--key", "Enable", "false"], check=False)
        subprocess.run(["kwriteconfig6", "--file", kde_globals, "--group", "UiSettings", "--key", "ColorScheme", "Ambxst"], check=False)
        subprocess.run(["kwriteconfig6", "--notify", "--file", kde_globals, "--group", "General", "--key", "AccentColor", primary_rgb], check=False)
        subprocess.run(["kwriteconfig6", "--notify", "--file", kde_globals, "--group", "Icons", "--key", "Theme", "Tela-circle-ambxst"], check=False)

        color_schemes_dir = os.path.join(home, ".local/share/color-schemes")
        os.makedirs(color_schemes_dir, exist_ok=True)
        import shutil
        shutil.copyfile(kde_globals, os.path.join(color_schemes_dir, "Ambxst.colors"))

    subprocess.run(["gsettings", "set", "org.gnome.desktop.interface", "gtk-theme", gtk_theme], check=False)
    subprocess.run(["gsettings", "set", "org.gnome.desktop.interface", "icon-theme", "Tela-circle-ambxst"], check=False)
    subprocess.run(["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", color_scheme], check=False)

    # 6. Update Brave & Chromium flags
    for flags_file in [
        os.path.join(home, ".config/brave-flags.conf"),
        os.path.join(home, ".config/chromium-flags.conf"),
    ]:
        with open(flags_file, "w") as fp:
            fp.write("""--ozone-platform-hint=auto
--gtk-version=4
""")

    # 7. Sync Ambxst SDDM Theme if installed
    sddm_sync = os.path.join(home, ".local/bin/ambxst-sddm-sync")
    if os.path.exists(sddm_sync) and os.access(sddm_sync, os.X_OK):
        subprocess.run([sddm_sync], check=False)

    print("recolor_theme completed successfully.")

if __name__ == "__main__":
    main()
