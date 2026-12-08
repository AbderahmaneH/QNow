"""Regenerates every QNow logo asset from tools/brand/mark.py.

Usage: pip install pillow && python tools/brand/make_icons.py
"""
import glob, math, os, re, sys
sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image
from mark import icon, _shapes, INK, PAPER, TEAL

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..') + os.sep
WHITE = (255, 255, 255, 255)

def margin_for(size):  # a little more mark on tiny icons
    return 0.2 if size >= 120 else 0.16

# In-app logo (rounded, transparent corners)
icon(1024).save(R + 'assets/images/qnow_logo.png', optimize=True)

# Android legacy launcher icons
for d, s in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
    icon(s, margin=margin_for(s)).save(R + f'android/app/src/main/res/mipmap-{d}/ic_launcher.png', optimize=True)

# Android adaptive icon: foreground in the 66dp safe zone of 108dp, plus a monochrome layer
for d, s in {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}.items():
    icon(s, bg=None, margin=0.27).save(R + f'android/app/src/main/res/drawable-{d}/ic_launcher_foreground.png', optimize=True)
    icon(s, bg=None, ring=WHITE, dots=WHITE, margin=0.27).save(R + f'android/app/src/main/res/drawable-{d}/ic_launcher_monochrome.png', optimize=True)

# iOS: full-bleed square, no alpha (iOS applies its own mask)
for f in glob.glob(R + 'ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png'):
    s = Image.open(f).size[0]
    im = icon(s, rounded=False, margin=margin_for(s))
    bg = Image.new('RGB', im.size, INK[:3]); bg.paste(im, mask=im.split()[3]); bg.save(f, optimize=True)

# Website
icon(192).save(R + 'website/assets/logo.png', optimize=True)
icon(64, margin=0.15).save(R + 'website/assets/favicon.png', optimize=True)

# Notification status icon as a vector (white, 24x24 viewport)
g = _shapes()
bx0, by0, bx1, by1 = g['bbox']
k = 20 / max(bx1 - bx0, by1 - by0)
ox, oy = 12 - k * (bx0 + bx1) / 2, 12 - k * (by0 + by1) / 2
r, w = g['r'] * k, g['w'] * k
a0, a1 = g['gap_mid'] + g['gap'] / 2, g['gap_mid'] - g['gap'] / 2
p = lambda a: (ox + r * math.cos(math.radians(a)), oy + r * math.sin(math.radians(a)))
(sx, sy), (ex, ey) = p(a0), p(a1)
circ = lambda x, y, rad: f'M{x - rad:.2f},{y:.2f}a{rad:.2f},{rad:.2f} 0 1,0 {2 * rad:.2f},0a{rad:.2f},{rad:.2f} 0 1,0 {-2 * rad:.2f},0z'
dots = ''.join(circ(ox + k * dx, oy + k * dy, k * rd) for dx, dy, rd in g['dots'])
xml = f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Monochrome status-bar icon: the QNow mark (a Q whose tail is a line of people). -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:strokeColor="#FFFFFFFF"
        android:strokeWidth="{w:.2f}"
        android:strokeLineCap="round"
        android:pathData="M{sx:.2f},{sy:.2f}A{r:.2f},{r:.2f} 0 1,1 {ex:.2f},{ey:.2f}" />
    <path
        android:fillColor="#FFFFFFFF"
        android:pathData="{dots}" />
</vector>
'''
open(R + 'android/app/src/main/res/drawable/ic_stat_qnow.xml', 'w', newline='\n').write(xml)
print('assets written')
