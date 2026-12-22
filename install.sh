#!/usr/bin/env bash
# Install the Claude sessions tray + the GNOME window-focus extension.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
EXT_UUID="claude-focus@corentin-core.github.io"
TRAY_DEST="$HOME/.local/share/claude-sessions"
EXT_DEST="$HOME/.local/share/gnome-shell/extensions/$EXT_UUID"
CLAUDE_ICON="/usr/share/icons/hicolor/256x256/apps/claude-desktop.png"

echo "→ Dependencies"
if ! /usr/bin/python3 -c 'import gi; gi.require_version("Gtk", "3.0"); gi.require_version("AyatanaAppIndicator3", "0.1")' 2>/dev/null; then
    echo "  /usr/bin/python3 lacks PyGObject, GTK 3 or Ayatana AppIndicator. On Debian or Ubuntu:" >&2
    echo "    sudo apt install python3-gi gir1.2-gtk-3.0 gir1.2-ayatanaappindicator3-0.1 gir1.2-notify-0.7" >&2
    exit 1
fi

echo "→ Tray applet"
mkdir -p "$TRAY_DEST/icons"
cp "$HERE/tray/tray.py" "$TRAY_DEST/tray.py"
chmod +x "$TRAY_DEST/tray.py"

# Icon: the Claude logo from a local desktop install if present, otherwise the
# bundled fallback (generic spark). new_with_path resolves "claude" to .png or .svg.
rm -f "$TRAY_DEST/icons/claude.png" "$TRAY_DEST/icons/claude.svg"
if [ -f "$CLAUDE_ICON" ]; then
    ICON_FILE="$TRAY_DEST/icons/claude.png"
    cp "$CLAUDE_ICON" "$ICON_FILE"
else
    ICON_FILE="$TRAY_DEST/icons/claude.svg"
    cp "$HERE/assets/claude-fallback.svg" "$ICON_FILE"
    echo "  (Claude desktop logo not found → fallback icon)"
fi

echo "→ GNOME extension ($EXT_UUID)"
mkdir -p "$EXT_DEST/schemas"
cp "$HERE/gnome-extension/$EXT_UUID/metadata.json" "$EXT_DEST/"
cp "$HERE/gnome-extension/$EXT_UUID/extension.js" "$EXT_DEST/"
cp "$HERE/gnome-extension/$EXT_UUID/schemas/"*.gschema.xml "$EXT_DEST/schemas/"
glib-compile-schemas "$EXT_DEST/schemas/"

echo "→ Autostart at login"
mkdir -p "$HOME/.config/autostart"
cat > "$HOME/.config/autostart/claude-sessions-tray.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Claude Sessions
Comment=Claude Code sessions waiting for an instruction
Exec=/usr/bin/python3 $TRAY_DEST/tray.py
Icon=$ICON_FILE
Terminal=false
X-GNOME-Autostart-enabled=true
EOF

cat <<EOF

✓ Installed.

Final steps (once):
  1. Enable the extension:
       gnome-extensions enable $EXT_UUID
  2. Log out and back in: GNOME loads the extension, and autostart starts the tray.

Updating instead? Restart the tray to load the new version:
  pkill -f claude-sessions/tray.py; setsid /usr/bin/python3 $TRAY_DEST/tray.py </dev/null >/dev/null 2>&1 &
A change to the extension still needs a relog.

Conversation palette: Super+K from anywhere (after the relog).
To change the shortcut:
  gsettings --schemadir "$EXT_DEST/schemas" \\
    set org.gnome.shell.extensions.claude-focus toggle-palette "['<Super>k']"

Focus check (a VSCode window "myproject" open in the background):
  gdbus call --session --dest io.github.corentin_core.ClaudeFocus \\
    --object-path /io/github/corentin_core/ClaudeFocus \\
    --method io.github.corentin_core.ClaudeFocus.FocusWindow "myproject"
EOF
