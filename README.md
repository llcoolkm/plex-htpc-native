# plex-htpc-native ☠️

> *"I'm Guybrush Threepwood, and me video be BLACK as the bilge!"*

Sail yer **Plex HTPC** atop yer **host Mesa** instead o' the barnacle-crusted
graphics stack stowed in the snap — and banish the curse o' **black video**,
**half-drawn frames o' the damned**, and **havin' to relaunch the grog-soaked
player thrice afore a picture deigns to show**. Aaarrr.

---

## The Curse (symptoms, ye scurvy sufferer)

- Video be **black as LeChuck's heart**, or only **shards o' the frame** appear.
- Ye must **quit and relaunch Plex again and again** like a cursed voyage that
  never makes port.
- The ship's log (`~/.local/share/plex/Logs/Plex HTPC.log`, or under
  `~/snap/plex-htpc/common/Logs/`) overfloweth with ill omens:
  ```
  [Web] [Lightning] Shader has no implementation for render target: qe
  vaapi: libva: /snap/.../dri/radeonsi_drv_video.so init failed
  vaapi: libva: va_openDriver() returns 2
  ```

Strikes hardest on yer newer AMD iGPUs — the **Radeon 880M / 890M**
(RDNA 3.5, `gfx1150`, codename "Strix") — and any graphics chip younger than
the snap's mouldering driver.

## Why ye be cursed (the root o' the rot)

Plex HTPC for Linux be **closed treasure** — shipped as a prebuilt binary, its
map sealed. The **snap** lashes that binary to its *own* GPU userspace by way o'
the `graphics-core20` interface → **`mesa-core20` (Mesa ~21.2.6, vintage 2021)**.

A GPU forged after that Mesa hath **no workin' driver** aboard her:

| Deck | Mesa |
|------|------|
| Yer modern host (Ubuntu 25.10 / 26.04 an' the like) | 26.x — knows yer GPU |
| Plex HTPC snap (`graphics-core20`) | **21.2.6 (2021)** — knows it not |

So both the WebGL figurehead ("Lightning") **and** the mpv video output be
painted by a driver that cannae steer yer GPU. A relaunch merely re-rolls the
GL dice — *that's* why it "sometimes" works after a few tries, like waitin' on
a fair wind.

Re-packagin' won't save ye: snap, flatpak, an' the raw tarball ALL haul the
same 2022-vintage `radeonsi_drv_video.so` / `libEGL` / `libva` in the hold.
Same curse, fancier chest.

## Liftin' the Curse (the cure, ye clever dog)

Plex's own launcher (`Plex.sh`) only chains itself to the rotten driver **when
`$SNAP` be set**:

```sh
if [ -n "$SNAP" ]; then
  export LIBVA_DRIVERS_PATH=${SNAP}/lib/dri   # <- the cursed amulet
fi
```

Run the **same payload natively** (no `$SNAP`, no chains) an' the graphics seek
the host:

- Maroon the payload at `/opt/plex-htpc`.
- Keep Plex's own Qt6/mpv crew in `lib/`, but **clap the bundled
  `libva*`/`libdrm*` in irons** an' NEVER let `usr/lib` (the old Mesa) board the
  library path — so `libGL`/`libEGL`/`libgbm`/`libva` an' the VA driver come from
  **host Mesa**. `lib/libEGL.so.1` be the trusty GLVND quartermaster; he stays,
  for he merely points to the host's vendor driver.
- Ferry aboard only the genuinely-ancient **non-GPU** libs yer host has cast
  overboard (`libwebp.so.6`, `libxml2.so.2`, `libffi.so.7`, `libpulsecommon-*`)
  from a private `compat-lib/` dinghy.

The reward — the player now names yer true GPU an' driver:

```
OpenGL VENDOR: AMD  RENDERER: AMD Radeon 890M Graphics (radeonsi, strix1, ACO ...)
   VERSION: 4.6 (Compatibility Profile) Mesa 26.0.3
```

…the Lightning shader curses fall silent, an' video plays on the FIRST try
with hardware decode. *That's* the second biggest upgrade I've ever seen.

## Hoist it aboard (install)

Easiest plunder be an installed snap (used only as a source o' loot):

```sh
sudo snap install plex-htpc      # if ye haven't got it already, matey
git clone https://github.com/llcoolkm/plex-htpc-native
cd plex-htpc-native
./install.sh                     # copies /snap/plex-htpc/current -> /opt/plex-htpc
```

Or point her at an extracted payload / Plex tarball:

```sh
./install.sh /path/to/PlexHTPC-1.71.x-linux-x86_64.tar.bz2
```

She'll ferry yer existin' snap login/library to `~/.local/share/plex`, nail up
an app-grid sign, an' bark out yer next orders.

Once she sails true, ye may scuttle the snap (yer config be safe ashore):

```sh
sudo snap remove plex-htpc       # to Davy Jones with ye
```

## Launchin' from Steam (Big Picture, ye landlubber's helm)

If ye launch Plex from a **non-Steam shortcut**, re-aim it (with **Steam
CLOSED**, lest it overwrite yer work like a mutinous deckhand):

- **Target / Exe:** `/opt/plex-htpc/plex-native.sh`
- **Start In:** `/opt/plex-htpc/`

Or let the cabin boy do it (an' set the icon) for ye:

```sh
python3 tools/steam-shortcut.py --name "Plex HTPC" \
    --exe /opt/plex-htpc/plex-native.sh \
    --startdir /opt/plex-htpc/ \
    --icon /opt/plex-htpc/meta/gui/icon.png
```

## Walk the plank (uninstall)

```sh
./uninstall.sh            # scuttles /opt/plex-htpc, spares yer config
./uninstall.sh --purge    # sends yer config to the briny deep too
```

## Heed these warnings, or ye'll be shark bait

- **Unsupported by Plex.** Ye be sailin' their binary outside their harbour.
- A future Plex build might want a ship's lib yer distro doesn't carry; the
  installer will name the scallywag (`apt install` it, or drop it in
  `compat-lib/`).
- Tested on Ubuntu 26.04 + Mesa 26.0.3 + Radeon 890M (gfx1150). Other modern
  GPUs/distros should sail the same seas.

> *Look behind ye — a three-headed monkey!* …made ye look. Now go watch yer film.

## License

MIT — see [LICENSE](LICENSE). Free as the seven seas.
This crew be **not** affiliated with nor endorsed by Plex, Inc.
"Plex" be a trademark o' Plex, Inc. (savvy?).
