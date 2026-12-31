"""Refuse a built web folder or APK that lacks an icon, picture or font.

python scripts/aset.py app/build/web
python scripts/aset.py app/build/app/outputs/flutter-apk/app-release.apk
"""
import io, json, pathlib, re, sys, zipfile
from fontTools.ttLib import TTFont

ROOT = pathlib.Path(__file__).resolve().parents[1]


def check(built):
    built = pathlib.Path(built)
    if built.is_file():
        z = zipfile.ZipFile(built)
        names, base = set(z.namelist()), 'assets/flutter_assets/'
        read = lambda n: z.read(base + n) if base + n in names else None
    else:
        read = lambda n: p.read_bytes() if (p := built / 'assets' / n).is_file() else None
    code = '\n'.join(p.read_text('utf8') for p in (ROOT / 'app/lib').glob('*.dart'))
    used = set(re.findall(r'\bIcons\.(\w+)', code))
    table = next((ROOT / '.local/pub-cache/hosted/pub.dev').glob('material_ui-*/lib/src/icons.dart')).read_text('utf8')
    points = {n: int(c, 16) for n, c in re.findall(r'static const IconData (\w+)\s*=\s*IconData\(\s*(0x[0-9a-fA-F]+)', table)}
    bad = [f'unknown icon {n}' for n in sorted(used - points.keys())]
    font = read('fonts/MaterialIcons-Regular.otf')
    if font is None:
        bad.append('icon font')
    else:
        glyphs = TTFont(io.BytesIO(font)).getBestCmap()
        bad += [f'icon {n}' for n in sorted(used & points.keys()) if points[n] not in glyphs]
    # What pubspec.yaml ships: single files, or folders with their 2.0x and 3.0x.
    listed = re.findall(r'^\s*- (?:asset: )?(assets/\S+)', (ROOT / 'app/pubspec.yaml').read_text('utf8'), re.M)
    files = []
    for entry in listed:
        p = ROOT / 'app' / entry
        folder, pattern = (p, '*') if p.is_dir() else (p.parent, p.name)
        files += [f for d in (folder, *folder.glob('?.0x')) for f in d.glob(pattern) if f.is_file()]
    files = sorted(set(files))
    for p in files:
        name = p.relative_to(ROOT / 'app').as_posix()
        if read(name) != p.read_bytes():
            bad.append(name)
    for family in json.loads(read('FontManifest.json') or b'[]'):
        for f in family['fonts']:
            if not read(f['asset']):
                bad.append('font ' + f['asset'])
    return bad, len(used), len(files)


if __name__ == '__main__':
    bad, icons, files = check(sys.argv[1])
    if bad:
        sys.exit('Missing: ' + ', '.join(bad))
    print(f'{icons} icons and {files} files present')
