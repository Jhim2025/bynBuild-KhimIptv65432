#!/usr/bin/env python3
"""يضبط Android بعد توليد المنصة: الصلاحيات، بث HTTP/HTTPS، المشغّلات الخارجية، اسم التطبيق، وخلفية البدء."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = ROOT / 'android' / 'app'
MAIN = APP / 'src' / 'main'
MANIFEST = MAIN / 'AndroidManifest.xml'

if not MANIFEST.exists():
    print('خطأ: لا يوجد AndroidManifest.xml. شغّل flutter create أولًا.')
    sys.exit(1)

text = MANIFEST.read_text(encoding='utf-8')

# 1) الصلاحيات
for permission in ['android.permission.INTERNET', 'android.permission.ACCESS_NETWORK_STATE', 'android.permission.WAKE_LOCK']:
    if permission not in text:
        text = re.sub(
            r'(<manifest[^>]*>)',
            lambda m, p=permission: m.group(1) + '\n    <uses-permission android:name="' + p + '" />',
            text,
            count=1,
        )

# 2) اسم التطبيق + قبول روابط HTTP العادية بجانب HTTPS
app_tag = re.search(r'<application\b[^>]*>', text)
if app_tag:
    tag = app_tag.group(0)
    new_tag = re.sub(r'android:label="[^"]*"', 'android:label="Jhim_Iptv"', tag)
    if 'android:label=' not in new_tag:
        new_tag = new_tag[:-1] + ' android:label="Jhim_Iptv">'
    if 'usesCleartextTraffic' in new_tag:
        new_tag = re.sub(r'android:usesCleartextTraffic="[^"]*"', 'android:usesCleartextTraffic="true"', new_tag)
    else:
        new_tag = new_tag[:-1] + ' android:usesCleartextTraffic="true">'
    text = text.replace(tag, new_tag, 1)

# 3) السماح برؤية المشغّلات الخارجية (أندرويد 11+)
queries = '''
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:mimeType="video/*" />
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="http" />
        </intent>
        <package android:name="org.videolan.vlc" />
        <package android:name="com.mxtech.videoplayer.ad" />
        <package android:name="com.mxtech.videoplayer.pro" />
    '''
if '<queries>' in text:
    if 'org.videolan.vlc' not in text:
        text = text.replace('</queries>', queries + '</queries>', 1)
else:
    text = text.replace('<application', '<queries>' + queries + '</queries>\n    <application', 1)

MANIFEST.write_text(text, encoding='utf-8')

# 4) شاشة بدء داكنة بدل الوميض الأبيض
launch = '''<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item>
        <shape android:shape="rectangle">
            <solid android:color="#0D1016" />
        </shape>
    </item>
</layer-list>
'''
for rel in ['drawable/launch_background.xml', 'drawable-v21/launch_background.xml']:
    f = MAIN / 'res' / rel
    if f.exists():
        f.write_text(launch, encoding='utf-8')

print('تم ضبط Android: الصلاحيات، HTTP/HTTPS، المشغّلات الخارجية، اسم التطبيق.')
