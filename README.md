# plex-htpc-native

Run **Plex HTPC** on Linux against your **host Mesa** instead of the ancient
graphics stack bundled in the snap — curing **black video**, **partial/garbled
frames**, and **needing to restart the player several times** on modern GPUs.

---

## Symptoms this fixes

- Video is **black**, or only **fragments** of the frame render.
- You must **exit and relaunch Plex several times** before a title plays.
- The log (`~/.local/share/plex/Logs/Plex HTPC.log`, or under
  `~/snap/plex-htpc/common/Logs/`) is full of:
  ```
  [Web] [Lightning] Shader has no implementation for render target: qe
  vaapi: libva: /snap/.../dri/radeonsi_drv_video.so init failed
  vaapi: libva: va_openDriver() returns 2
  ```

Most common on recent AMD iGPUs — e.g. **Radeon 880M / 890M** (RDNA 3.5,
`gfx1150` / "Strix") — and any GPU newer than the snap's bundled driver.

## Root cause

Plex HTPC for Linux is **closed-source** and is shipped as a prebuilt binary.
The **snap** wraps that binary together with its own GPU userspace via the
`graphics-core20` interface → **`mesa-core20` (Mesa ~21.2.6, from 2021)**.

A GPU released after that Mesa simply has no working driver in it:

| Layer | Mesa |
|------|------|
| Modern host (e.g. Ubuntu 25.10/26.04) | 26.x — knows the GPU |
| Plex HTPC snap (`graphics-core20`) | **21.2.6 (2021)** — does not |

So both the WebGL UI ("Lightning") **and** the mpv video output are painted
through a driver that can't drive the GPU. A restart just re-rolls the GL init,
which is why it "sometimes" works after a few tries.

Re-packaging doesn't help: snap, flatpak and the raw tarball all carry the same
2022-era `radeonsi_drv_video.so` / `libEGL` / `libva` inside the payload.

## The fix

Plex's launcher (`Plex.sh`) only forces the bundled driver **when `$SNAP` is
set**:

```sh
if [ -n "$SNAP" ]; then
  export LIBVA_DRIVERS_PATH=${SNAP}/lib/dri
fi
```

Run the **same payload natively** (no `$SNAP`) and graphics resolve to the host:

- Copy the payload to `/opt/plex-htpc`.
- Keep Plex's own Qt6/mpv libs in `lib/`, but **retire** its bundled
  `libva*`/`libdrm*` and never put `usr/lib` (old Mesa) on the library path —
  so `libGL`/`libEGL`/`libgbm`/`libva` + the VA driver come from **host Mesa**.
  `lib/libEGL.so.1` is the GLVND dispatcher and is kept; it forwards to the
  host vendor driver.
- Supply only the genuinely-old, **non-GPU** libs the host has dropped
  (`libwebp.so.6`, `libxml2.so.2`, `libffi.so.7`, `libpulsecommon-*`) from a
  private `compat-lib/`.

Result — the player now reports your real GPU/driver:

```
OpenGL VENDOR: AMD  RENDERER: AMD Radeon 890M Graphics (radeonsi, strix1, ACO ...)
   VERSION: 4.6 (Compatibility Profile) Mesa 26.0.3
```

…the Lightning shader errors stop, and video plays on the first try with
hardware decode.

## Install

Easiest source is an installed snap (used only as a file source):

```sh
sudo snap install plex-htpc      # if you don't already have it
git clone https://github.com/llcoolkm/plex-htpc-native
cd plex-htpc-native
./install.sh                     # copies /snap/plex-htpc/current -> /opt/plex-htpc
```

Or point it at an extracted payload / Plex tarball:

```sh
./install.sh /path/to/PlexHTPC-1.71.x-linux-x86_64.tar.bz2
```

The installer migrates your existing snap login/library config to
`~/.local/share/plex`, adds an app-grid entry, and prints next steps.

Once it works you can retire the snap (config already migrated):

```sh
sudo snap remove plex-htpc
```

## Launching from Steam (Big Picture / controller HTPC)

If you launch Plex from a **non-Steam shortcut**, repoint it (with **Steam
closed**) so it runs the native launcher:

- **Target / Exe:** `/opt/plex-htpc/plex-native.sh`
- **Start In:** `/opt/plex-htpc/`

Or use the helper to do it (and set the icon) automatically:

```sh
python3 tools/steam-shortcut.py --name "Plex HTPC" \
    --exe /opt/plex-htpc/plex-native.sh \
    --startdir /opt/plex-htpc/ \
    --icon /opt/plex-htpc/meta/gui/icon.png
```

## Uninstall

```sh
./uninstall.sh            # removes /opt/plex-htpc, keeps your config
./uninstall.sh --purge    # also removes ~/.local/share/plex
```

## Caveats

- **Unsupported by Plex.** You're running their binary outside their packaging.
- A future Plex build could need a system library your distro doesn't ship;
  the installer will tell you which one (`apt install` it, or drop it in
  `compat-lib/`).
- Tested on Ubuntu 26.04 + Mesa 26.0.3 + Radeon 890M (gfx1150). Other modern
  GPUs/distros should work the same way.

## License

MIT — see [LICENSE](LICENSE).
