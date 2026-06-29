#!/usr/bin/env bash
# Make native Plex HTPC walk the plank. Spares yer config ($USERDATA) unless
# ye pass --purge, in which case it goes to the briny deep. Aaarrr.
set -euo pipefail
PREFIX=${PREFIX:-/opt/plex-htpc}
USERDATA=${USERDATA:-$HOME/.local/share/plex}
say(){ printf '\033[1;33m==>\033[0m %s\n' "$*"; }

say "Sendin' $PREFIX to Davy Jones (sudo) ..."
sudo rm -rf "$PREFIX"
rm -f "$HOME/.local/share/applications/plex-htpc-native.desktop"
update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true

if [ "${1:-}" = "--purge" ]; then
  say "Purgin' yer config $USERDATA to the deep ..."
  rm -rf "$USERDATA"
else
  say "Yer config be safe ashore at $USERDATA (use --purge to drown it too)."
fi
say "Done. Hoist the snap again with: sudo snap install plex-htpc"
