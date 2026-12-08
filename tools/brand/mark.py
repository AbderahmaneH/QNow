"""QNow mark: a Q whose tail is a short line of people (three dots)."""
import math, sys
from PIL import Image, ImageDraw

INK = (31, 36, 39, 255)
PAPER = (238, 242, 241, 255)
TEAL = (61, 189, 177, 255)
SS = 4

def _shapes():
    """Mark geometry in abstract units: ring + three dots."""
    r, w = 1.0, 0.42
    gap_mid, gap = 45, 46
    ux, uy = math.cos(math.radians(gap_mid)), math.sin(math.radians(gap_mid))
    dots, dist = [], r + w * 0.15
    rads = [w * 0.62, w * 0.5, w * 0.4]
    for i, rad in enumerate(rads):
        dist += (rads[i - 1] if i else 0) + rad + w * 0.32
        dots.append((ux * dist, uy * dist, rad))
    xs = [-(r + w / 2)] + [x + rd for x, _, rd in dots] + [r + w / 2]
    ys = [-(r + w / 2)] + [y + rd for _, y, rd in dots] + [r + w / 2]
    return dict(r=r, w=w, gap_mid=gap_mid, gap=gap, dots=dots, bbox=(min(xs), min(ys), max(xs), max(ys)))

def draw_mark(d, S, box, ring, dots_col):
    """Draw the mark fitted and centred in box=(x0,y0,x1,y1)."""
    g = _shapes()
    bx0, by0, bx1, by1 = g['bbox']
    k = min((box[2] - box[0]) / (bx1 - bx0), (box[3] - box[1]) / (by1 - by0))
    ox = (box[0] + box[2]) / 2 - k * (bx0 + bx1) / 2
    oy = (box[1] + box[3]) / 2 - k * (by0 + by1) / 2
    P = lambda x, y: (ox + k * x, oy + k * y)
    r, w = g['r'] * k, g['w'] * k
    cx, cy = P(0, 0)
    a0, a1 = g['gap_mid'] + g['gap'] / 2, g['gap_mid'] - g['gap'] / 2 + 360
    d.arc([cx - r - w / 2, cy - r - w / 2, cx + r + w / 2, cy + r + w / 2], a0, a1, fill=ring, width=int(w))
    for a in (a0, a1):
        x, y = cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=ring)
    for dx, dy, rad in g['dots']:
        x, y = P(dx, dy)
        d.ellipse([x - rad * k, y - rad * k, x + rad * k, y + rad * k], fill=dots_col)

def icon(size, bg=INK, ring=PAPER, dots=TEAL, rounded=True, margin=0.2):
    S = size * SS
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if bg is not None:
        if rounded:
            d.rounded_rectangle([0, 0, S - 1, S - 1], int(S * 0.225), fill=bg)
        else:
            d.rectangle([0, 0, S - 1, S - 1], fill=bg)
    m = S * margin
    draw_mark(d, S, (m, m, S - m, S - m), ring, dots)
    return im.resize((size, size), Image.LANCZOS)
