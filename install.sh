#!/usr/bin/env bash
#
# plex-htpc-native — sail Plex HTPC atop yer HOST Mesa instead o' the
# barnacle-crusted graphics stack stowed in the snap/flatpak. Aaarrr.
#
# Why ye be cursed: the Plex HTPC snap hauls its own GPU userspace
# (graphics-core20 -> mesa-core20, Mesa ~21.2.6 o' the year 2021). On a newer
# GPU (e.g. AMD RDNA3.5 "Strix"/gfx1150, Radeon 880M/890M) that driver be too
# old: the figurehead renders black or in shards ("[Lightning] Shader has no
# implementation for render target") an' hardware decode founders
# ("radeonsi_drv_video.so init failed").
#
# This here script lifts Plex's own prebuilt booty out o' the snap an' runs it
# natively, so libGL/libEGL/libva seek yer host Mesa, whilst only the
# genuinely-ancient, non-GPU support libs be ferried from a private compat hold.
#
# Orders:
#   ./install.sh                 # plunder an installed plex-htpc snap for parts
#   ./install.sh /path/to/dir    # use an already-extracted payload dir
#   ./install.sh PlexHTPC-*.tar.bz2   # use a downloaded Plex tarball
#
set -euo pipefail

PREFIX=${PREFIX:-/opt/plex-htpc}
USERDATA=${USERDATA:-$HOME/.local/share/plex}
ARCH=x86_64-linux-gnu
SRC=${1:-}

say(){ printf '\033[1;33m==>\033[0m %s\n' "$*"; }
die(){ printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

# Libs that MUST hail from the host (the whole point o' this voyage).
# Aught matchin' these be never bundled; the host Mesa/DRM/VA crew wins the day.
is_gpu_lib(){
  case "$1" in
    libEGL*|libGL*|libGLX*|libGLdispatch*|libOpenGL*|libgbm*|libglapi*|\
    libdrm*|libva*|libvdpau*|libgallium*|*_dri.so|*_drv_video.so) return 0;;
    *) return 1;;
  esac
}

# --- find the buried treasure (the payload) ---------------------------------
TMPDIR_EXTRACT=
if [ -z "$SRC" ]; then
  for d in /snap/plex-htpc/current /var/lib/snapd/snap/plex-htpc/current; do
    [ -e "$d/bin/Plex" ] && { SRC=$(readlink -f "$d"); break; }
  done
  [ -n "$SRC" ] || die "No source given an' nary a plex-htpc snap in sight. Either:
  - install the snap once:  sudo snap install plex-htpc
  - or hand me a payload dir / Plex tarball:  ./install.sh PlexHTPC-*.tar.bz2"
elif [ -f "$SRC" ]; then
  TMPDIR_EXTRACT=$(mktemp -d)
  say "Crackin' open the chest $SRC ..."
  tar -xf "$SRC" -C "$TMPDIR_EXTRACT"
  SRC=$(dirname "$(find "$TMPDIR_EXTRACT" -name Plex -path '*/bin/Plex' | head -1)")
  SRC=$(dirname "$SRC")
fi
[ -x "$SRC/bin/Plex" ] || die "Couldn't spy bin/Plex under: $SRC (no booty here, matey)"
say "Treasure be at: $SRC"

# --- haul the payload aboard ------------------------------------------------
say "Stowin' the payload at $PREFIX (sudo, by yer leave) ..."
sudo mkdir -p "$PREFIX"
sudo cp -a "$SRC/." "$PREFIX/"
sudo rm -rf "$PREFIX/gnome-platform"          # empty in snap; host GNOME supplies it
sudo chown -R "$(id -u):$(id -g)" "$PREFIX"

# --- clap the bundled GPU libs in irons so the host crew steers --------------
say "Clappin' the bundled GPU libs (libva/libdrm/...) in irons at lib/_disabled ..."
mkdir -p "$PREFIX/lib/_disabled"
for f in "$PREFIX"/lib/*; do
  b=$(basename "$f")
  [ "$b" = _disabled ] && continue
  # keep the GLVND dispatcher (it forwards to the host vendor driver)
  case "$b" in libEGL.so.1|libGLdispatch.so.0) continue;; esac
  if is_gpu_lib "$b"; then mv "$f" "$PREFIX/lib/_disabled/"; fi
done

# --- stock the compat-lib dinghy: only non-GPU libs the host cast overboard --
say "Roundin' up the missin' non-GPU libs into compat-lib ..."
mkdir -p "$PREFIX/compat-lib"
DONORS=( "$PREFIX/usr/lib/$ARCH" )
DONORS+=( $(ls -d /snap/core2*/*/usr/lib/$ARCH 2>/dev/null || true) )
DONORS+=( $(ls -d /snap/gnome-*/*/usr/lib/$ARCH 2>/dev/null || true) )

find_lib(){ # $1 soname -> echo path to a real file providing it
  local so=$1 p
  for base in "$PREFIX/usr/lib/$ARCH" "${DONORS[@]}"; do
    p=$(find "$base" -maxdepth 2 -name "$so" 2>/dev/null | head -1) || true
    [ -n "$p" ] && { readlink -f "$p"; return 0; }
  done
  return 1
}

for pass in 1 2 3 4 5; do
  missing=$(LD_LIBRARY_PATH="$PREFIX/lib:$PREFIX/compat-lib:$PREFIX" \
            ldd "$PREFIX/bin/Plex" "$PREFIX/bin/QtWebEngineProcess" 2>/dev/null \
            | awk '/not found/{print $1}' | sort -u)
  [ -z "$missing" ] && break
  for so in $missing; do
    if is_gpu_lib "$so"; then
      echo "  ! $so be a host GPU lib an' it's gone overboard — install yer distro's Mesa/libva, ye barnacle." >&2
      continue
    fi
    if real=$(find_lib "$so"); then
      cp -a "$real" "$PREFIX/compat-lib/"
      ln -sf "$(basename "$real")" "$PREFIX/compat-lib/$so"
      echo "  + hauled aboard $so  <-  $real"
    else
      echo "  ? couldn't find hide nor hair o' $so in any donor hold" >&2
    fi
  done
done

# --- carve the helm (launcher) ----------------------------------------------
say "Carvin' the helm $PREFIX/plex-native.sh ..."
cat > "$PREFIX/plex-native.sh" <<EOF
#!/bin/sh
# The helm o' native Plex HTPC — host Mesa / hardware decode. Carved by install.sh.
BASE_DIR=$PREFIX
# lib = Plex's own Qt/mpv crew; compat-lib = only the old non-GPU libs the host lacks.
# usr/lib be DELIBERATELY left ashore (it holds the old Mesa — let the host win).
export LD_LIBRARY_PATH=\$BASE_DIR/lib:\$BASE_DIR/compat-lib:\$BASE_DIR:\$LD_LIBRARY_PATH
export LC_ALL=C.UTF-8
export QML_IMPORT_PATH=\$BASE_DIR/qml/:\$QML_IMPORT_PATH
export QML2_IMPORT_PATH=\$BASE_DIR/qml/:\$QML2_IMPORT_PATH
export QT_PLUGIN_PATH=\$BASE_DIR/plugins/:\$QT_PLUGIN_PATH
export QTWEBENGINEPROCESS_PATH=\$BASE_DIR/bin/QtWebEngineProcess
export QTDIR=\$BASE_DIR
export QT_QPA_PLATFORM_PLUGIN_PATH=\$BASE_DIR/plugins/platforms:\$QT_QPA_PLATFORM_PLUGIN_PATH
export FONTCONFIG_PATH=\${FONTCONFIG_PATH:-/etc/fonts}
export DISABLE_WAYLAND=\${DISABLE_WAYLAND:-1}
export QTWEBENGINE_DISABLE_SANDBOX=1
export PLEX_USERDATA_DIR=\${PLEX_USERDATA_DIR:-$USERDATA}
export PLEX_CACHE_DIR=\$PLEX_USERDATA_DIR
export PLEX_STORAGE_INI_DIR=\$PLEX_USERDATA_DIR
export PLEX_LOG_DIR=\$PLEX_USERDATA_DIR/Logs
export PLEX_RESOURCE_PATH=\$BASE_DIR/resources
export PLEX_MEDIA_SERVER_RESOURCES=\$BASE_DIR/resources
# \$SNAP left unset on purpose -> Plex won't chain LIBVA_DRIVERS_PATH to its old cursed driver
[ -z "\$PLEX_KEEP_SESSION_MANAGER" ] && unset SESSION_MANAGER
exec "\$BASE_DIR"/bin/Plex "\$@"
EOF
chmod +x "$PREFIX/plex-native.sh"

# --- ferry yer existing snap config (login/library) ashore ------------------
if [ -d "$HOME/snap/plex-htpc/common" ] && [ ! -e "$USERDATA/Plex Media Server" ]; then
  say "Ferryin' yer snap config ashore -> $USERDATA ..."
  mkdir -p "$USERDATA"
  rsync -a "$HOME/snap/plex-htpc/common/" "$USERDATA/"
fi

# --- nail up the tavern sign (desktop entry) --------------------------------
say "Nailin' up the app-grid sign ..."
APPS="$HOME/.local/share/applications"; mkdir -p "$APPS"
ICON="$PREFIX/meta/gui/icon.png"; [ -e "$ICON" ] || ICON=plex
cat > "$APPS/plex-htpc-native.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Plex HTPC
Comment=Plex HTPC (native, host Mesa / hardware decode)
Exec=$PREFIX/plex-native.sh
Icon=$ICON
Terminal=false
Categories=Audio;Music;Video;Player;Media;
StartupNotify=false
EOF
update-desktop-database "$APPS" 2>/dev/null || true

[ -n "$TMPDIR_EXTRACT" ] && rm -rf "$TMPDIR_EXTRACT"

cat <<EOF

$(say "Done, an' a fine haul it be. Aaarrr.")
  Set sail:      $PREFIX/plex-native.sh   (or "Plex HTPC" in yer app grid)
  Confirm host Mesa steers the ship, after ye play somethin':
      grep -i 'GL_RENDERER' "$USERDATA/Logs/Plex HTPC.log"
  Ye may now scuttle the snap (yer config be safe ashore):
      sudo snap remove plex-htpc

Steam crew: re-aim yer non-Steam shortcut so Target/StartIn point at
  $PREFIX/plex-native.sh  an'  $PREFIX/  (do it with Steam CLOSED, savvy?).
EOF
