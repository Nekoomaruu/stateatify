#!/usr/bin/env bash
# Build Stateatify and install it for the current user (no root):
#   ~/.local/share/stateatify-app/stateatify   the app
#   ~/.local/bin/stateatify                   a link to it, for the command line
#   an entry in the application launcher, and the icon
# Running it again updates the install. Pass --skip-build to install what is
# already built. Data lives elsewhere (~/.local/share/stateatify) and is not touched.
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
if [[ "${1:-}" != --skip-build ]]; then
    npm run build
    cargo build --release --features tauri/custom-protocol --manifest-path src-tauri/Cargo.toml --jobs "${CARGO_BUILD_JOBS:-2}"
fi
data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
app_dir="$data_home/stateatify-app"
bin_dir="$HOME/.local/bin"
desktop_dir="$data_home/applications"
mkdir -p -- "$app_dir" "$bin_dir" "$desktop_dir"

# The new binary is moved into place in one step, so a running Stateatify
# keeps its old file until it is restarted.
install -m755 src-tauri/target/release/stateatify-rs "$app_dir/stateatify.new"
mv -f -- "$app_dir/stateatify.new" "$app_dir/stateatify"
ln -sfn -- "$app_dir/stateatify" "$bin_dir/stateatify.new"
mv -fT -- "$bin_dir/stateatify.new" "$bin_dir/stateatify"

for size in 32 128; do
    icon_dir="$data_home/icons/hicolor/${size}x${size}/apps"
    mkdir -p -- "$icon_dir"
    install -m644 "src-tauri/icons/${size}x${size}.png" "$icon_dir/stateatify.png"
done
icon_dir="$data_home/icons/hicolor/256x256/apps"
mkdir -p -- "$icon_dir"
install -m644 "src-tauri/icons/128x128@2x.png" "$icon_dir/stateatify.png"

# Desktop Exec uses desktop-entry quoting, not shell escaping.
python3 - "$app_dir/stateatify" "$desktop_dir/stateatify.desktop" <<'PY'
import pathlib, sys
exe = sys.argv[1].replace('\\', '\\\\').replace('"', '\\"').replace('`', '\\`').replace('$', '\\$').replace('%', '%%')
pathlib.Path(sys.argv[2]).write_text(
    '[Desktop Entry]\nType=Application\nName=Stateatify\n'
    'Comment=Synced Spotify lyrics on your Discord status\n'
    f'Exec="{exe}"\nIcon=stateatify\nTerminal=false\n'
    'Categories=AudioVideo;Audio;\nStartupWMClass=stateatify\n')
PY

# What the first beta installed under other names.
rm -f -- "$desktop_dir/com.stateatify.app.desktop" "$app_dir/stateatify-rs" "$data_home/icons/hicolor/256x256/apps/com.stateatify.app.png"
# An autostart entry written by the beta starts the binary that was just removed.
autostart="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/StateatifyDesktop.desktop"
if [[ -f "$autostart" ]] && grep -q 'stateatify-app/stateatify-rs' "$autostart"; then
    sed -i "s|stateatify-app/stateatify-rs|stateatify-app/stateatify|" "$autostart"
fi

if command -v update-desktop-database >/dev/null; then update-desktop-database "$desktop_dir" || true; fi
if command -v gtk-update-icon-cache >/dev/null; then gtk-update-icon-cache -qtf "$data_home/icons/hicolor" 2>/dev/null || true; fi
echo "Installed. Start it from the application launcher, or run: $bin_dir/stateatify"
echo "Command-line actions for key bindings: stateatify --help"
