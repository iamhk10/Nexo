"""Regenerates every launcher icon from one drawing. Run: python3 tool/make_icons.py"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 1024


def path(*parts):
    p = os.path.join(ROOT, *parts)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    return p


def gradient(w, h):
    top, mid, bottom = (86, 156, 255), (10, 89, 247), (6, 52, 176)
    small = Image.new('RGB', (64, 64))
    for y in range(64):
        for x in range(64):
            t = (x + y) / 126
            a, b, k = (top, mid, t * 2) if t < .5 else (mid, bottom, t * 2 - 1)
            small.putpixel((x, y), tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3)))
    return small.resize((w, h), Image.BICUBIC).convert('RGBA')


def mark(scale=1.0, color=(255, 255, 255, 255), rings=True):
    """An "N" drawn as a link between two devices, inside soft ripples."""
    big = S * 2
    layer = Image.new('RGBA', (big, big))
    d = ImageDraw.Draw(layer)
    c = big / 2

    def pt(x, y):
        return (c + x * scale * 2, c + y * scale * 2)

    if rings:
        for radius, alpha in ((430, 34), (340, 52)):
            r = radius * scale * 2
            d.ellipse((c - r, c - r, c + r, c + r), outline=color[:3] + (alpha,), width=int(18 * scale * 2))
    w = int(84 * scale * 2)
    points = [pt(-170, 190), pt(-170, -190), pt(170, 190), pt(170, -190)]
    d.line(points, fill=color, width=w, joint='curve')
    for x, y in (points[0], points[3]):
        r = 82 * scale * 2
        d.ellipse((x - r, y - r, x + r, y + r), fill=color)
    for x, y in points[1:3]:
        d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=color)
    return layer.resize((S, S), Image.LANCZOS)


def rounded(img, radius):
    mask = Image.new('L', (img.width * 4, img.height * 4))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width, mask.height), radius * 4, fill=255)
    out = img.copy()
    out.putalpha(mask.resize(img.size, Image.LANCZOS))
    return out


def save(img, size, *parts):
    img.resize((size, size), Image.LANCZOS).save(path(*parts))


square = Image.alpha_composite(gradient(S, S), mark())
soft = rounded(square, 225)
# Desktop icons keep a transparent margin.
desktop = Image.new('RGBA', (S, S))
desktop.paste(rounded(square, 225).resize((880, 880), Image.LANCZOS), (72, 72))

res = 'android/app/src/main/res'
for name, k in (('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)):
    save(soft, int(48 * k), res, f'mipmap-{name}', 'ic_launcher.png')
    save(gradient(S, S), int(108 * k), res, f'mipmap-{name}', 'ic_launcher_background.png')
    save(mark(.72), int(108 * k), res, f'mipmap-{name}', 'ic_launcher_foreground.png')
    save(mark(.72, rings=False), int(108 * k), res, f'mipmap-{name}', 'ic_launcher_monochrome.png')
with open(path(res, 'mipmap-anydpi-v26', 'ic_launcher.xml'), 'w') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
''')

ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
with open(path(ios, 'Contents.json')) as f:
    for item in json.load(f)['images']:
        px = round(float(item['size'].split('x')[0]) * int(item['scale'][0]))
        square.convert('RGB').resize((px, px), Image.LANCZOS).save(path(ios, item['filename']))

for px in (16, 32, 64, 128, 256, 512, 1024):
    save(desktop, px, 'macos/Runner/Assets.xcassets/AppIcon.appiconset', f'app_icon_{px}.png')
desktop.save(path('windows/runner/resources/app_icon.ico'), sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])

square.convert('RGB').resize((512, 512), Image.LANCZOS).save(path('store', 'icon_512.png'))

banner = gradient(1024, 500)
banner.alpha_composite(mark().resize((420, 420), Image.LANCZOS), (40, 40))
d = ImageDraw.Draw(banner)
fonts = os.path.join(ROOT, 'assets', 'fonts')
d.text((500, 160), 'Nexo', font=ImageFont.truetype(f'{fonts}/PlusJakartaSans-ExtraBold.ttf', 120), fill='white')
d.text((506, 310), 'Share files nearby. No internet.', font=ImageFont.truetype(f'{fonts}/PlusJakartaSans-SemiBold.ttf', 28), fill=(225, 236, 255))
banner.convert('RGB').save(path('store', 'feature_graphic_1024x500.png'))
