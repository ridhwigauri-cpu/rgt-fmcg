"""Logo se saare app icons + splash images banata hai.

Usage (app/ folder ke andar se):
    pip install pillow numpy
    python tools/make_icons.py --source /path/to/logo.png

Kya banata hai:
  assets/logo.png, logo_mark.png, logo_white.png, logo_mark_white.png
  android/app/src/main/res/mipmap-*/ic_launcher.png
  android/app/src/main/res/drawable-nodpi/splash_logo.png
  ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png
  ios/Runner/Assets.xcassets/LaunchImage.imageset/*.png
  store/play-store-icon-512.png
"""
import argparse
import json
import os

import numpy as np
from PIL import Image

APP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def cutout(src_path):
    """White background hata kar transparent logo banata hai."""
    im = Image.open(src_path).convert('RGBA')
    a = np.array(im).astype(np.float32)
    rgb = a[:, :, :3]
    mn = rgb.min(axis=2)
    alpha = np.clip((250.0 - mn) / (250.0 - 210.0) * 255.0, 0, 255)
    alpha[alpha < 6] = 0
    return Image.fromarray(np.dstack([rgb, alpha]).astype(np.uint8), 'RGBA')


def crop_content(img, box=None):
    a = np.array(img)
    mask = a[:, :, 3] > 10
    if box:
        x0, y0, x1, y1 = box
        ys, xs = np.where(mask[y0:y1, x0:x1])
        return img.crop((x0 + xs.min(), y0 + ys.min(), x0 + xs.max() + 1, y0 + ys.max() + 1))
    ys, xs = np.where(mask)
    return img.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))


def split_point(img):
    """Wordmark se pehle ka khaali column (mark alag karne ke liye)."""
    mask = np.array(img)[:, :, 3] > 10
    cols = mask.any(axis=0)
    x = min(250, max(0, len(cols) - 1))
    while x < len(cols) and cols[x]:
        x += 1
    return x


def square_icon(mark, size, pad_ratio=0.07):
    canvas = Image.new('RGBA', (size, size), (255, 255, 255, 255))
    inner = int(size * (1 - 2 * pad_ratio))
    scale = min(inner / mark.width, inner / mark.height)
    resized = mark.resize((max(1, int(mark.width * scale)), max(1, int(mark.height * scale))),
                          Image.LANCZOS)
    canvas.alpha_composite(resized, ((size - resized.width) // 2, (size - resized.height) // 2))
    return canvas


def on_white(img):
    bg = Image.new('RGBA', img.size, (255, 255, 255, 255))
    bg.alpha_composite(img)
    return bg.convert('RGB')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--source', required=True, help='logo image (png/jpg)')
    args = ap.parse_args()

    assets = os.path.join(APP, 'assets')
    os.makedirs(assets, exist_ok=True)

    cut = cutout(args.source)
    full = crop_content(cut)
    split = split_point(full)
    mark = crop_content(full, (0, 0, split + 2, full.height))

    full_small = full.resize((1000, int(full.height * 1000 / full.width)), Image.LANCZOS)
    mark_big = mark.resize((int(mark.width * 480 / mark.height), 480), Image.LANCZOS)
    full_small.save(os.path.join(assets, 'logo.png'))
    mark_big.save(os.path.join(assets, 'logo_mark.png'))
    on_white(full_small).save(os.path.join(assets, 'logo_white.png'))
    on_white(mark_big).save(os.path.join(assets, 'logo_mark_white.png'))
    print('assets/ updated')

    for dpi, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
        path = os.path.join(APP, 'android/app/src/main/res', f'mipmap-{dpi}', 'ic_launcher.png')
        if os.path.isdir(os.path.dirname(path)):
            square_icon(mark, px).convert('RGB').save(path, optimize=True)
    print('android launcher icons updated')

    splash_dir = os.path.join(APP, 'android/app/src/main/res/drawable-nodpi')
    os.makedirs(splash_dir, exist_ok=True)
    splash = full_small.resize((700, int(full_small.height * 700 / full_small.width)), Image.LANCZOS)
    on_white(splash).save(os.path.join(splash_dir, 'splash_logo.png'), optimize=True)
    print('android splash updated')

    icon_dir = os.path.join(APP, 'ios/Runner/Assets.xcassets/AppIcon.appiconset')
    contents = json.load(open(os.path.join(icon_dir, 'Contents.json')))
    for entry in contents['images']:
        fname = entry.get('filename')
        if not fname:
            continue
        px = int(round(float(entry['size'].split('x')[0]) * int(entry['scale'].replace('x', ''))))
        square_icon(mark, px).convert('RGB').save(os.path.join(icon_dir, fname), optimize=True)
    print('ios app icons updated')

    li = os.path.join(APP, 'ios/Runner/Assets.xcassets/LaunchImage.imageset')
    for fname, px in (('LaunchImage.png', 220), ('LaunchImage@2x.png', 440), ('LaunchImage@3x.png', 660)):
        img = full_small.resize((px, int(full_small.height * px / full_small.width)), Image.LANCZOS)
        on_white(img).save(os.path.join(li, fname), optimize=True)
    print('ios launch images updated')

    store = os.path.join(APP, 'store')
    os.makedirs(store, exist_ok=True)
    square_icon(mark, 512).convert('RGB').save(os.path.join(store, 'play-store-icon-512.png'), optimize=True)
    full_small.save(os.path.join(store, 'logo-full.png'))
    print('store assets updated')


if __name__ == '__main__':
    main()
