#!/usr/bin/env python3
"""Re-aim a Steam *non-Steam* shortcut at a new Exe/StartDir/icon. Aaarrr.

Carves Steam's binary shortcuts.vdf in place (leavin' a .bak in the bilge).
Run with Steam CLOSED, else that mutinous deckhand overwrites yer work on exit.

Example:
  python3 tools/steam-shortcut.py --name "Plex HTPC" \
      --exe /opt/plex-htpc/plex-native.sh \
      --startdir /opt/plex-htpc/ \
      --icon /opt/plex-htpc/meta/gui/icon.png
"""
import argparse, glob, os, struct, sys, collections, shutil, time

def parse(b, i):
    d = collections.OrderedDict()
    while True:
        t = b[i]; i += 1
        if t == 0x08:
            return d, i
        j = b.index(0, i); key = b[i:j].decode('utf-8', 'replace'); i = j + 1
        if t == 0x00:
            v, i = parse(b, i); d[key] = v
        elif t == 0x01:
            j = b.index(0, i); d[key] = b[i:j].decode('utf-8', 'replace'); i = j + 1
        elif t == 0x02:
            d[key] = struct.unpack('<i', b[i:i+4])[0]; i += 4
        else:
            raise ValueError('unknown type %d at %d' % (t, i))

def ser(d):
    out = bytearray()
    for k, v in d.items():
        if isinstance(v, dict):
            out += b'\x00' + k.encode() + b'\x00' + ser(v) + b'\x08'
        elif isinstance(v, int):
            out += b'\x02' + k.encode() + b'\x00' + struct.pack('<i', v)
        else:
            out += b'\x01' + k.encode() + b'\x00' + v.encode('utf-8') + b'\x00'
    return bytes(out)

def find_vdfs():
    pats = [
        '~/.steam/steam/userdata/*/config/shortcuts.vdf',
        '~/.steam/debian-installation/userdata/*/config/shortcuts.vdf',
        '~/.local/share/Steam/userdata/*/config/shortcuts.vdf',
        '~/.var/app/com.valvesoftware.Steam/data/Steam/userdata/*/config/shortcuts.vdf',
        '~/snap/steam/common/.local/share/Steam/userdata/*/config/shortcuts.vdf',
    ]
    out = []
    for p in pats:
        out += glob.glob(os.path.expanduser(p))
    return out

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--name', required=True, help='AppName of the shortcut to edit')
    ap.add_argument('--exe', required=True)
    ap.add_argument('--startdir', required=True)
    ap.add_argument('--icon', default=None)
    ap.add_argument('--vdf', default=None, help='explicit shortcuts.vdf path')
    a = ap.parse_args()

    vdfs = [a.vdf] if a.vdf else find_vdfs()
    if not vdfs:
        sys.exit('Nary a shortcuts.vdf in any port. Add the shortcut in Steam once, or pass --vdf.')

    q = lambda s: s if s.startswith('"') else '"%s"' % s
    changed_any = False
    for path in vdfs:
        b = open(path, 'rb').read()
        root, _ = parse(b, 0)
        sc = root.get('shortcuts', {})
        hit = False
        for e in sc.values():
            if e.get('AppName') == a.name or e.get('appname') == a.name:
                e['Exe'] = q(a.exe)
                e['StartDir'] = q(a.startdir)
                if a.icon:
                    e['icon'] = a.icon
                e['ShortcutPath'] = ''
                e['LaunchOptions'] = ''
                hit = True
        if hit:
            shutil.copy2(path, '%s.bak.%d' % (path, int(time.time())))
            open(path, 'wb').write(b'\x00shortcuts\x00' + ser(sc) + b'\x08\x08')
            print('re-aimed:', path)
            changed_any = True
        else:
            print('no "%s" shortcut aboard %s' % (a.name, path))
    if not changed_any:
        sys.exit('Nothin\' re-aimed, ye scallywag. Be the AppName exactly "%s"?' % a.name)
    print('Done. Restart Steam to load yer new bearings. Aaarrr.')

if __name__ == '__main__':
    main()
