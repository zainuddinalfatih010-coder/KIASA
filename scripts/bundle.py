"""Assemble the minimal hosted service in .local/release/service. Allowlist only, no secrets."""
import json, pathlib, re, shutil, subprocess, sys
root = pathlib.Path(__file__).resolve().parents[1]
out = root / '.local/release/service'
files = [*('platform/' + n for n in ('config.cjs', 'store.cjs', 'server.cjs', 'workflow.cjs', 'kirana.cjs', 'registers.cjs', 'household.cjs',
                                     'recording.cjs', 'journal.cjs', 'seed.cjs', 'passport.cjs')),
         'package.json', 'package-lock.json', 'kirana/lab.js', 'evidence/m5-1/normalize.cjs', 'fixtures/demo-home.json', '.local/integrated/catalog.json',
         'app/assets/type/roboto-regular.ttf', 'app/assets/type/roboto_license.txt']
if out.exists():
    # Only ever this generated directory. Keep a deploy clone's git metadata.
    for child in out.iterdir():
        if child.name != '.git':
            shutil.rmtree(child) if child.is_dir() else child.unlink()
for name in files:
    target = out / name
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(root / name, target)
web = root / 'app/build/web'
assert (web / 'index.html').exists(), 'Build the web release first'
public = out / 'public'
public.mkdir()
for name in ('index.html', 'monitor.css', 'monitor.js', 'registers.js', 'connected.js'):
    shutil.copyfile(root / 'care-monitor' / name, public / name)
shutil.copytree(root / 'care-monitor/preview', public / 'preview')
shutil.copytree(web, public / 'mobile', ignore=shutil.ignore_patterns('*.map', '*.symbols', '.last_build_id'))
(out / 'api').mkdir()
shutil.copyfile(root / 'deploy/index.js', out / 'api/index.js')
shutil.copyfile(root / 'deploy/vercel.json', out / 'vercel.json')
commit = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=root, text=True).strip()
dirty = subprocess.check_output(['git', 'status', '--porcelain', '-uno', '--', '.', ':!evidence/release'], cwd=root, text=True).strip()
(out / 'SOURCE').write_text(commit + (' (uncommitted changes)' if dirty else '') + '\n', encoding='utf8')
secret = re.compile(rb'AIza[0-9A-Za-z_-]{35}|-----BEGIN [A-Z ]*PRIVATE KEY|"private_key"\s*:\s*"')
found = [str(p) for p in out.rglob('*') if p.is_file() and '.git' not in p.parts and secret.search(p.read_bytes())]
if found:
    sys.exit('Refused, possible secret in ' + ', '.join(found))
# Every local file that a page names must be in the bundle. Book pages never are.
missing = []
for page in [p for p in public.rglob('*') if p.suffix in ('.html', '.css', '.js') and 'canvaskit' not in p.parts]:
    text = page.read_text('utf8')
    if '/book/' in text:
        missing.append(f'{page.name} still uses a book page')
    if page.suffix == '.html':
        for name in re.findall(r'(?:href|src)="([^"#:]+)"', text):
            target = public / name.lstrip('/') if name.startswith('/') else page.parent / name
            if name not in ('/', './', '/mobile/') and not (target.is_file() or (target / 'index.html').is_file()):
                missing.append(f'{page.name} names {name}')
for icon in json.loads((public / 'mobile/manifest.json').read_text('utf8'))['icons']:
    if not (public / 'mobile' / icon['src']).is_file():
        missing.append('manifest names ' + icon['src'])
from aset import check
missing += check(root / 'app/build/web')[0]
if missing:
    sys.exit('Refused, ' + ', '.join(missing))
sizes = [p.stat().st_size for p in out.rglob('*') if p.is_file() and '.git' not in p.parts]
print(f'Bundle {len(sizes)} files, {sum(sizes)/1e6:.1f} MB, source {commit[:7]}{" dirty" if dirty else ""}')
