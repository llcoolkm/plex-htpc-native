#!/usr/bin/env bash
# Remove the native Plex HTPC install. Leaves your config ($USERDATA) intact
# unless you pass --purge.
set -euo pipefail
PREFIX=${PREFIX:-/opt/plex-htpc}
USERDATA=${USERDATA:-$HOME/.local/share/plex}
say(){ printf '\033[1;33m==>\033[0m %s\n' "$*"; }

say "Removing $PREFIX (sudo) ..."
sudo rm -rf "$PREFIX"
rm -f "$HOME/.local/share/applications/plex-htpc-native.desktop"
update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true

if [ "${1:-}" = "--purge" ]; then
  say "Purging config $USERDATA ..."
  rm -rf "$USERDATA"
else
  say "Config kept at $USERDATA (use --purge to remove)."
fi
say "Done. (Re)install the snap with: sudo snap install plex-htpc"
