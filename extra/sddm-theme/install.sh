#!/usr/bin/env bash
set -e

THEME_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME_NAME="ambxst"
SDDM_THEMES_DIR="/usr/share/sddm/themes"
CONF_DIR="/etc/sddm.conf.d"
CONF_FILE="$CONF_DIR/ambxst.conf"

# Determine target user
if [ -n "$SUDO_USER" ]; then
    TARGET_USER="$SUDO_USER"
    USER_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)
else
    TARGET_USER="$(whoami)"
    USER_HOME="$HOME"
fi

echo "=========================================="
echo "    Ambxst SDDM Theme Installation        "
echo "=========================================="

if [ "$EUID" -ne 0 ]; then
    echo " Error: Root privileges required for system installation."
    echo "Please run: sudo ./install.sh"
    exit 1
fi

echo "Installing theme to $SDDM_THEMES_DIR/$THEME_NAME..."
mkdir -p "$SDDM_THEMES_DIR/$THEME_NAME"
cp -r "$THEME_DIR"/* "$SDDM_THEMES_DIR/$THEME_NAME/"

# Set user ownership so ambxst-sddm-sync can update wallpaper/colors without sudo!
echo "Configuring permissions for user '$TARGET_USER'..."
chown -R "$TARGET_USER:$TARGET_USER" "$SDDM_THEMES_DIR/$THEME_NAME"
chmod -R a+rX "$SDDM_THEMES_DIR/$THEME_NAME"

# Configure SDDM
echo "Activating '$THEME_NAME' in SDDM configuration..."
mkdir -p "$CONF_DIR"
cat << EOF > "$CONF_FILE"
[Theme]
Current=$THEME_NAME
EOF

if [ -f "$CONF_DIR/the_hyde_project.conf" ]; then
    sed -i "s|^Current=.*|Current=$THEME_NAME|" "$CONF_DIR/the_hyde_project.conf"
fi

# Enable tap to click on SDDM
echo "Enabling tap-to-click on touchpad for SDDM..."
mkdir -p /etc/X11/xorg.conf.d
cat << 'EOF' > /etc/X11/xorg.conf.d/30-touchpad.conf
Section "InputClass"
    Identifier "touchpad"
    Driver "libinput"
    MatchIsTouchpad "on"
    Option "Tapping" "on"
    Option "NaturalScrolling" "true"
EndSection
EOF

# Install dynamic sync command to ~/.local/bin/ambxst-sddm-sync
BIN_DIR="$USER_HOME/.local/bin"
mkdir -p "$BIN_DIR"
cp "$THEME_DIR/ambxst-sddm-sync" "$BIN_DIR/ambxst-sddm-sync"
chmod +x "$BIN_DIR/ambxst-sddm-sync"
chown "$TARGET_USER:$TARGET_USER" "$BIN_DIR/ambxst-sddm-sync"

echo "Syncing active wallpaper and color palette..."
su - "$TARGET_USER" -c "$BIN_DIR/ambxst-sddm-sync" || true

echo ""
echo "=========================================="
echo " Ambxst SDDM Theme successfully installed!"
echo "=========================================="
echo ""
echo "• The theme is now active for SDDM on boot."
echo "• Dynamic updates are enabled: whenever you change your wallpaper"
echo "  or color scheme in Ambxst, SDDM will automatically sync in the"
echo "  background with ZERO sudo prompts."
echo "• You can also sync manually at any time with:"
echo "    ambxst-sddm-sync"
echo ""
