"""Creează iconițele iOS și Android din tool/icons (vezi render_icons_test.dart)."""
import json
import os
import re

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICONS = os.path.join(ROOT, 'tool', 'icons')


def load(name):
    return Image.open(os.path.join(ICONS, name)).convert('RGBA')


# iOS: pătrat plin, fără transparență (iOS rotunjește singur colțurile).
square = load('pulsup_square.png').convert('RGB')
ios_dir = os.path.join(ROOT, 'ios/Runner/Assets.xcassets/AppIcon.appiconset')
with open(os.path.join(ios_dir, 'Contents.json')) as f:
    for img in json.load(f)['images']:
        name = img.get('filename')
        if not name:
            continue
        pt = float(img['size'].split('x')[0])
        scale = int(img['scale'].rstrip('x'))
        px = round(pt * scale)
        square.resize((px, px), Image.LANCZOS).save(os.path.join(ios_dir, name))

# Android clasic: pătrat rotunjit.
res = os.path.join(ROOT, 'android/app/src/main/res')
rounded = load('pulsup_rounded.png')
legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
adaptive = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
fg = load('pulsup_foreground.png')
bg = load('pulsup_background.png').convert('RGB')
for density, px in legacy.items():
    d = os.path.join(res, f'mipmap-{density}')
    os.makedirs(d, exist_ok=True)
    rounded.resize((px, px), Image.LANCZOS).save(os.path.join(d, 'ic_launcher.png'))
    ap = adaptive[density]
    fg.resize((ap, ap), Image.LANCZOS).save(os.path.join(d, 'ic_launcher_foreground.png'))
    bg.resize((ap, ap), Image.LANCZOS).save(os.path.join(d, 'ic_launcher_background.png'))

anydpi = os.path.join(res, 'mipmap-anydpi-v26')
os.makedirs(anydpi, exist_ok=True)
with open(os.path.join(anydpi, 'ic_launcher.xml'), 'w') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
''')
print('ok')
