"""Re-theme the template's 512x512 store icons to the TOXIC / HARDCORE look:
blue -> toxic green, green outer glow, slime drips, biohazard badge.
usage: python3 tools/toxic_icons.py original/ icons/"""
import sys, os, glob, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
src, out = sys.argv[1], sys.argv[2]
FONT = '/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf'
TOXIC = (140, 255, 40); DARK = (25, 60, 5)

def recolor(im, shift_blue=True):
    a = np.array(im.convert('RGBA')).astype(np.float32) / 255
    rgb, al = a[..., :3], a[..., 3:]
    hsv = np.array(Image.fromarray((rgb * 255).astype(np.uint8)).convert('HSV')).astype(np.float32)
    h = hsv[..., 0] * 360 / 255
    if shift_blue:
        m = (h > 170) & (h < 260) & (hsv[..., 1] > 40)
        hsv[..., 0][m] = 88 * 255 / 360   # toxic lime
        hsv[..., 1][m] = np.minimum(255, hsv[..., 1][m] * 1.1)
    rgb2 = np.array(Image.fromarray(hsv.astype(np.uint8), 'HSV').convert('RGB')).astype(np.float32) / 255
    return Image.fromarray((np.concatenate([rgb2, al], -1) * 255).astype(np.uint8), 'RGBA')

def drips(size, alpha, seed):
    """One merged slime shape (drips + rounded heads), outlined in black."""
    rnd = random.Random(seed)
    mask = Image.new('L', size, 0); d = ImageDraw.Draw(mask)
    shine = Image.new('RGBA', size, (0, 0, 0, 0)); ds = ImageDraw.Draw(shine)
    a = np.array(alpha)
    ys, xs = np.nonzero(a > 128)
    if len(xs) == 0: return Image.new('RGBA', size, (0, 0, 0, 0))
    lo, hi = xs.min() + 70, xs.max() - 60
    for k in range(3):
        x = int(lo + (hi - lo) * (k + rnd.uniform(0.25, 0.75)) / 3)
        col = ys[xs == x]
        if len(col) == 0: continue
        y = int(col.max()) - 34
        L = rnd.randint(45, 85); w = rnd.randint(26, 36)
        d.polygon([(x - w, y), (x + w, y), (x + w // 2, y + 24), (x - w // 2, y + 24)], fill=255)  # blob neck
        d.rounded_rectangle([x - w // 2, y + 8, x + w // 2, y + L], radius=w // 2, fill=255)
        d.ellipse([x - w // 2 - 7, y + L - w, x + w // 2 + 7, y + L + 14], fill=255)
        ds.ellipse([x - w // 2 + 1, y + L - w // 2 + 2, x - 3, y + L + 4], fill=(235, 255, 210, 230))
    # only keep drip pixels that hang below/outside the object
    obj = alpha.point(lambda v: 255 if v > 128 else 0)
    out_mask = ImageChops.subtract(mask, obj.filter(ImageFilter.MinFilter(9)))
    edge = out_mask.filter(ImageFilter.MaxFilter(11))
    layer = Image.new('RGBA', size, (10, 10, 10, 0)); layer.putalpha(edge)
    fill = Image.new('RGBA', size, TOXIC + (0,)); fill.putalpha(out_mask)
    layer.alpha_composite(fill)
    sh = shine.copy(); sh.putalpha(ImageChops.multiply(shine.split()[3], out_mask)); layer.alpha_composite(sh)
    return layer

def badge(size):
    s = 120; b = Image.new('RGBA', (s, s), (0, 0, 0, 0)); d = ImageDraw.Draw(b)
    d.ellipse([4, 4, s - 4, s - 4], fill=(20, 20, 20, 255), outline=TOXIC + (255,), width=8)
    c = s / 2
    for k in range(3):  # radiation trefoil
        st = -120 + k * 120
        d.pieslice([c - 44, c - 44, c + 44, c + 44], st - 30, st + 30, fill=TOXIC + (255,))
    d.ellipse([c - 16, c - 16, c + 16, c + 16], fill=(20, 20, 20, 255))
    d.ellipse([c - 10, c - 10, c + 10, c + 10], fill=TOXIC + (255,))
    return b

def toxify(im, seed, shift=True, with_badge=True):
    im = recolor(im.resize((512, 512)), shift)
    # shrink a bit to leave room for glow/drips
    im = im.resize((440, 440), Image.LANCZOS)
    canvas = Image.new('RGBA', (512, 512), (0, 0, 0, 0))
    base = Image.new('RGBA', (512, 512), (0, 0, 0, 0)); base.alpha_composite(im, (36, 20))
    alpha = base.split()[3]
    glow = Image.new('RGBA', (512, 512), TOXIC + (0,)); glow.putalpha(alpha.filter(ImageFilter.MaxFilter(15)).filter(ImageFilter.GaussianBlur(10)))
    canvas.alpha_composite(glow)
    canvas.alpha_composite(base)
    canvas.alpha_composite(drips((512, 512), alpha, seed))
    if with_badge: canvas.alpha_composite(badge(None), (384, 8))
    return canvas

def text_icon(text, seed, sub=None):
    im = Image.new('RGBA', (512, 512), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rounded_rectangle([56, 56, 456, 440], radius=80, fill=(28, 34, 24, 255), outline=(10, 10, 10, 255), width=14)
    d.rounded_rectangle([76, 76, 436, 420], radius=64, outline=TOXIC + (255,), width=10)
    f = ImageFont.truetype(FONT, 230)
    d.text((256, 230), text, font=f, anchor='mm', fill=TOXIC + (255,), stroke_width=12, stroke_fill=(10, 10, 10, 255))
    if sub:
        f2 = ImageFont.truetype(FONT, 72)
        d.text((256, 370), sub, font=f2, anchor='mm', fill=(255, 230, 40, 255), stroke_width=8, stroke_fill=(10, 10, 10, 255))
    return toxify(im, seed, shift=False)

os.makedirs(out, exist_ok=True)
for i, f in enumerate(sorted(glob.glob(os.path.join(src, '*', '*.png')))):
    if os.path.getsize(f) == 0: continue
    rel = os.path.relpath(f, src); os.makedirs(os.path.join(out, os.path.dirname(rel)), exist_ok=True)
    toxify(Image.open(f), i).save(os.path.join(out, rel)); print('icon', rel)
os.makedirs(os.path.join(out, 'Dev Products'), exist_ok=True)
text_icon('?', 101, '5 HINTS').save(os.path.join(out, 'Dev Products', '5 Hints.png'))
text_icon('?', 102, '20 HINTS').save(os.path.join(out, 'Dev Products', '20 Hints.png'))
print('icon hints x2')
