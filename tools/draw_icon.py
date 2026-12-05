#!/usr/bin/env python3
"""يرسم أيقونة التطبيق (3 ملفات في assets/). يمكنك استبدال أي ملف منها بتصميمك الخاص بنفس الاسم:
  assets/icon.png             أيقونة كاملة 1024×1024 (للأجهزة القديمة)
  assets/icon_foreground.png  الرسمة فقط على خلفية شفافة 1024×1024 (الأيقونة التكيفية)
  assets/icon_background.png  الخلفية 1024×1024 (الأيقونة التكيفية)
"""
import pathlib
from PIL import Image, ImageDraw

OUT = pathlib.Path(__file__).resolve().parent.parent / 'assets'
OUT.mkdir(exist_ok=True)
S = 2048          # الرسم بدقة مضاعفة ثم التصغير لنعومة الحواف
C1, C2 = (255, 59, 92), (109, 40, 217)   # وردي-أحمر إلى بنفسجي


def gradient(size):
    img = Image.new('RGB', (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            px[x, y] = tuple(int(C1[i] + (C2[i] - C1[i]) * t) for i in range(3))
    return img


def glyph(scale):
    """شاشة تلفاز بداخلها زر تشغيل وقاعدة تحتها، على خلفية شفافة."""
    layer = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = S / 2, S * 0.47

    def p(v):
        return v * S * scale

    w, h = p(0.52), p(0.38)
    box = (cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2)
    d.rounded_rectangle(box, radius=p(0.10), outline='white', width=int(p(0.05)))
    # مثلث التشغيل
    tw, th = p(0.15), p(0.18)
    tx = cx - tw * 0.35
    d.polygon([(tx, cy - th / 2), (tx, cy + th / 2), (tx + tw, cy)], fill='white')
    # القاعدة
    by = cy + h / 2 + p(0.07)
    d.rounded_rectangle((cx - p(0.12), by - p(0.02), cx + p(0.12), by + p(0.02)), radius=p(0.02), fill='white')
    d.rectangle((cx - p(0.02), cy + h / 2, cx + p(0.02), by), fill='white')
    return layer


def to1024(img):
    return img.resize((1024, 1024), Image.LANCZOS)


# الخلفية
bg = gradient(S)
to1024(bg).convert('RGB').save(OUT / 'icon_background.png')

# الرسمة وحدها (داخل المنطقة الآمنة للأيقونة التكيفية)
to1024(glyph(0.95)).save(OUT / 'icon_foreground.png')

# الأيقونة الكاملة بزوايا مدورة
full = bg.convert('RGBA')
full.alpha_composite(glyph(1.18))
mask = Image.new('L', (S, S), 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, S - 1, S - 1), radius=int(S * 0.22), fill=255)
full.putalpha(mask)
to1024(full).save(OUT / 'icon.png')
print('ok')
