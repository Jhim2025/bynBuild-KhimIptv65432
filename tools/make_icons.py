#!/usr/bin/env python3
"""يركّب أيقونات assets/ داخل مشروع Android المولَّد (يُشغَّل أثناء البناء)."""
import pathlib
import sys
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
ASSETS = ROOT / 'assets'
RES = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'

if not RES.exists():
    print('خطأ: لا يوجد android/app/src/main/res. شغّل flutter create أولًا.')
    sys.exit(1)

legacy = ASSETS / 'icon.png'
fg = ASSETS / 'icon_foreground.png'
bg = ASSETS / 'icon_background.png'
if not legacy.exists():
    print('خطأ: assets/icon.png غير موجود.')
    sys.exit(1)

# أيقونة الأجهزة القديمة (وتُستخدم أيضًا اسمًا احتياطيًا)
for name, size in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
    d = RES / f'mipmap-{name}'
    d.mkdir(parents=True, exist_ok=True)
    img = Image.open(legacy).convert('RGBA').resize((size, size), Image.LANCZOS)
    img.save(d / 'ic_launcher.png')
    img.save(d / 'ic_launcher_round.png')

# الأيقونة التكيفية (أندرويد 8 فأحدث)
if fg.exists() and bg.exists():
    nodpi = RES / 'drawable-nodpi'
    nodpi.mkdir(parents=True, exist_ok=True)
    Image.open(fg).convert('RGBA').resize((432, 432), Image.LANCZOS).save(nodpi / 'ic_launcher_foreground.png')
    Image.open(bg).convert('RGB').resize((432, 432), Image.LANCZOS).save(nodpi / 'ic_launcher_background.png')
    any26 = RES / 'mipmap-anydpi-v26'
    any26.mkdir(parents=True, exist_ok=True)
    xml = '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
    <monochrome android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>
'''
    (any26 / 'ic_launcher.xml').write_text(xml, encoding='utf-8')
    (any26 / 'ic_launcher_round.xml').write_text(xml, encoding='utf-8')
    print('تم تركيب الأيقونة التكيفية.')
else:
    print('تم تركيب الأيقونة العادية فقط.')
