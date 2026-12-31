"""Writes every logo file from kiasa.svg. Run after changing the master."""
import json, pathlib, re
import cv2, numpy as np
from PIL import Image, ImageDraw, ImageFont

here = pathlib.Path(__file__).resolve().parent
app = here.parents[1] / 'app'
res = app / 'android/app/src/main/res'
ROSE, WINE, WHITE = (205, 130, 151), (148, 38, 70), (255, 255, 255)
paths = re.findall(r' d="([^"]+)"', (here / 'kiasa.svg').read_text('utf8'))


def curve(points, n=48):
    t = np.linspace(0, 1, n)[:, None]
    while len(points) > 1:
        points = [a * (1 - t) + b * t for a, b in zip(points, points[1:])]
    return points[0]


def outline(d):
    v = np.array(re.findall(r'-?[\d.]+', d), float).reshape(-1, 2)
    return np.vstack([curve([v[i], *v[i + 1:i + 4]]) for i in range(0, len(v) - 1, 3)])


mark = [outline(d) for d in paths]


def fill(shape, size, over=16):
    """Coverage mask, each output pixel averaged from over x over samples."""
    w, h = size
    over = max(2, min(over, 16384 // max(size)))
    m = np.zeros((h * over, w * over), 'uint8')
    cv2.fillPoly(m, [np.round((p * over - .5) * 256).astype(np.int32) for p in shape], 255, shift=8)
    return m.reshape(h, over, w, over).mean((1, 3))


def paint(size, layers, back=None):
    """Flat colours with straight alpha, so no edge carries a halo."""
    w, h = size
    rgb, alpha = np.zeros((h, w, 3)), np.zeros((h, w))
    if back is not None:
        rgb[:], alpha[:] = WHITE, back
    for shape, colour in layers:
        a = (shape if isinstance(shape, np.ndarray) else fill(shape, size)) / 255
        total = a + alpha * (1 - a)
        rgb = np.where(total[..., None] > 0, (a[..., None] * np.array(colour) + (alpha * (1 - a))[..., None] * rgb) / np.maximum(total, 1e-9)[..., None], colour)
        alpha = total
    return Image.fromarray(np.dstack([rgb, alpha * 255]).round().astype('uint8'), 'RGBA')


def placed(size, radius):
    """The mark with its enclosing circle at radius * size, centred."""
    return [(p - 512) / 500 * radius * size + size / 2 for p in mark]


def rounded(size, inset, corner):
    a, b, r = inset * size, size - inset * size, corner * size
    q = [np.stack([x + r * np.cos(t), y + r * np.sin(t)], 1) for x, y, t in (
        (b - r, b - r, np.linspace(0, np.pi / 2, 40)), (a + r, b - r, np.linspace(np.pi / 2, np.pi, 40)),
        (a + r, a + r, np.linspace(np.pi, 1.5 * np.pi, 40)), (b - r, a + r, np.linspace(1.5 * np.pi, 2 * np.pi, 40)))]
    return fill([np.vstack(q)], (size, size)) / 255


def word(text, width, size):
    """Coverage of the name at a given width, starting at the left edge and centred on the height."""
    file, over = str(app / 'assets/type/outfit-semibold.ttf'), 4
    a, _, b, _ = ImageFont.truetype(file, 1000).getbbox(text)
    font = ImageFont.truetype(file, 1000 * width * over / (b - a))
    a, top, b, base = font.getbbox(text)
    m = Image.new('L', (size[0] * over, size[1] * over))
    ImageDraw.Draw(m).text(((size[0] - width) * over - a, (size[1] * over - top - base) / 2), text, 255, font)
    return np.asarray(m, float).reshape(size[1], over, size[0], over).mean((1, 3))


def save(image, path, **options):
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, **options)


# Masters.
save(paint((4096, 4096), [(placed(4096, .488), ROSE)]), here / 'kiasa-4096.png', optimize=True)

# In-app lockup. Same 262:78 box as before, so no layout moves.
w, h = 1572, 468
box = np.vstack(mark)
low, high = box.min(0), box.max(0)
k = (h - 12) / (high[1] - low[1])
sign = [(p - low) * k + 6 for p in mark]
start = round((high[0] - low[0]) * k) + 6 + 74
letters = word('kiasa', w - 6 - start, (w - 6, h))
letters = np.pad(letters, ((0, 0), (0, 6)))
lockup = paint((w, h), [(sign, ROSE), (letters, WINE)])
save(lockup, app / 'assets/kelopak/wordmark.webp', lossless=True, quality=100, method=6)
save(lockup, here / 'kiasa-nama.png', optimize=True)

# Android 8 and later: vector layers. Every launcher mask keeps the inner circle of 33 in 108.
scale = 31 / 500
vector = lambda colour: ('<vector xmlns:android="http://schemas.android.com/apk/res/android"\n    android:width="108dp" android:height="108dp"\n'
    '    android:viewportWidth="108" android:viewportHeight="108">\n'
    f'    <group android:scaleX="{scale}" android:scaleY="{scale}" android:translateX="{54 - 512 * scale:.3f}" android:translateY="{54 - 512 * scale:.3f}">\n'
    + ''.join(f'        <path android:fillColor="{colour}" android:pathData="{d}" />\n' for d in paths) + '    </group>\n</vector>\n')
(res / 'drawable/ic_mark.xml').write_text(vector('#cd8297'), 'utf8', newline='\n')
(res / 'mipmap-anydpi-v26').mkdir(exist_ok=True)
(res / 'mipmap-anydpi-v26/ic_launcher.xml').write_text(
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n    <background android:drawable="@android:color/white" />\n'
    '    <foreground android:drawable="@drawable/ic_mark" />\n    <monochrome android:drawable="@drawable/ic_mark" />\n</adaptive-icon>\n', 'utf8', newline='\n')
# Android 7: plain pictures.
for name, size in dict(mdpi=48, hdpi=72, xhdpi=96, xxhdpi=144, xxxhdpi=192).items():
    save(paint((size, size), [(placed(size, .39), ROSE)], rounded(size, .04, .2)), res / f'mipmap-{name}/ic_launcher.png', optimize=True)

# Web.
web = app / 'web'
(web / 'favicon.svg').write_text((here / 'kiasa.svg').read_text('utf8'), 'utf8', newline='\n')
small = [paint((n, n), [(placed(n, .5), ROSE)]) for n in (48, 32, 16)]
save(small[0], web / 'favicon.ico', sizes=[(48, 48), (32, 32), (16, 16)], append_images=small[1:])
for n in (192, 512):
    save(paint((n, n), [(placed(n, .43), ROSE)], rounded(n, 0, .2)), web / f'icons/icon-{n}.png', optimize=True)
    save(paint((n, n), [(placed(n, .385), ROSE)], np.ones((n, n))), web / f'icons/maskable-{n}.png', optimize=True)
save(paint((180, 180), [(placed(180, .4), ROSE)], np.ones((180, 180))).convert('RGB'), web / 'icons/apple-touch.png', optimize=True)
icons = [dict(src=f'icons/{kind}-{n}.png', sizes=f'{n}x{n}', type='image/png', purpose=use) for n in (192, 512) for kind, use in (('icon', 'any'), ('maskable', 'maskable'))]
(web / 'manifest.json').write_text(json.dumps(dict(name='Kiasa', short_name='Kiasa', lang='id', start_url='.', display='standalone',
    background_color='#fffbf7', theme_color='#fffbf7', icons=icons), indent=2) + '\n', 'utf8', newline='\n')
