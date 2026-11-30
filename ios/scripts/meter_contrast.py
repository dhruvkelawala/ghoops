"""Contrast of the effort meter captures (effort-rating-spec.md §14.5 method, background-spec §15.4).

Each item's ink against the 99th-percentile luminance of the ground in a 2 pt ring around its frame; ring pixels
brighter than 0.1 are other ink and are left out. Frames are the drawn glyphs or bars plus 1 pt. Bars use their token
colour as ink and leave the meter's other bars out of the ring (`ratio`); `vs_unlit` is the lit bar against an unlit
neighbour's drawn colour, for information. `echo_cap` puts the ink over the echo's 0.034 cap. Text uses its
98th-percentile drawn luminance. Reads 3x XCUITest captures from GHealthUITests.testRatingMeterTour (`rating-meter-<style>-<value>.png`).

Usage: python3 -I meter_contrast.py <png>[:value] ...
"""
import json
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from inner_contrast import read_png  # noqa: E402

S = 3
def lin(v):
    v /= 255
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
def lum(p): return 0.2126 * lin(p[0]) + 0.7152 * lin(p[1]) + 0.0722 * lin(p[2])
def hexrgb(h): return ((h >> 16) & 255, (h >> 8) & 255, h & 255)
def ratio(a, b): return round((max(a, b) + 0.05) / (min(a, b) + 0.05), 2)
def pct(vals, q):
    vals = sorted(vals); return vals[min(len(vals) - 1, int(q * len(vals)))] if vals else 0
ZONES = {"zone1": 0xAEC2CF, "zone2": 0x4699C4, "zone3": 0x59B797, "zone4": 0xFBAD5F, "zone5": 0xFD7138}
STEP = ["zone1", "zone1", "zone2", "zone2", "zone3", "zone3", "zone4", "zone4", "zone4", "zone5", "zone5"]

class Shot:
    def __init__(self, path):
        self.W, self.H, channels, rows = read_png(pathlib.Path(path))
        self.rgb = [tuple(row[x * channels:x * channels + 3]) for row in rows for x in range(self.W)]
        self.L = [lum(p) for p in self.rgb]
    def l(self, x, y): return self.L[y * self.W + x]
    def pixel(self, x, y): return self.rgb[y * self.W + x]
    def ring(self, box, skip=()):
        x0, y0, x1, y1 = box; g = []
        for y in range(y0 - 2 * S, y1 + 2 * S):
            for x in range(x0 - 2 * S, x1 + 2 * S):
                if x0 <= x < x1 and y0 <= y < y1: continue
                if any(a <= x < c and b <= y < d for a, b, c, d in skip): continue
                v = self.l(x, y)
                if v <= 0.1: g.append(v)
        return pct(g, 0.99)
    def bbox(self, win, thr):
        x0, y0, x1, y1 = win; xs, ys = [], []
        for y in range(y0, y1):
            for x in range(x0, x1):
                if self.l(x, y) > thr: xs.append(x); ys.append(y)
        return (min(xs), min(ys), max(xs) + 1, max(ys) + 1) if xs else None

def runs(shot, y, thr=0.045):
    out, start = [], None
    for x in range(0, shot.W):
        on = shot.l(x, y) > thr
        if on and start is None: start = x
        if not on and start is not None: out.append((start, x)); start = None
    return [r for r in out if 25 * S <= r[1] - r[0] <= 32 * S]

def measure(path, value):
    s = Shot(path); W = s.W; rows = []
    first = next(y for y in range(500 * S, 660 * S) if any(s.l(x, y) > 0.6 for x in range(150 * S, 252 * S)))
    last = next(y for y in range(first, first + 30 * S) if not any(s.l(x, y) > 0.6 for x in range(150 * S, 252 * S)))
    top = (first + last) // 2 - 25 * S  # the title is centred 25 pt below the sheet's top edge
    bottom = max(y for y in range(top + 150 * S, top + 260 * S) if len(runs(s, y)) == 11)
    bars = []
    for x0, x1 in runs(s, bottom - 6 * S):  # above the 4 pt corner radius, where a bar is full width
        cx = (x0 + x1) // 2; y0 = y1 = bottom - 6 * S
        while s.l(cx, y0 - 1) > 0.045: y0 -= 1
        while s.l(cx, y1) > 0.045: y1 += 1
        bars.append((x0, y0, x1, y1))
    assert len(bars) == 11, (path, len(bars))
    boxes = [(a - S, b - S, c + S, d + S) for a, b, c, d in bars]
    for n, box in enumerate(boxes):
        if value is None or n > value: continue
        ink = lum(hexrgb(ZONES[STEP[n]]))
        drawn = s.pixel((bars[n][0] + bars[n][2]) // 2, bars[n][3] - 6 * S)
        unlit = None
        if value < 10:
            u = bars[value + 1]; unlit = s.l((u[0] + u[2]) // 2, u[3] - 6 * S)
        rows.append({"item": f"bar {n} ({STEP[n]})", "min": 3, "drawn": "#%02X%02X%02X" % drawn,
                     "ratio": ratio(ink, s.ring(box, [b for i, b in enumerate(boxes) if i != n])),
                     "vs_unlit": ratio(ink, unlit) if unlit is not None else None, "echo_cap": ratio(ink, 0.034)})
    def text(name, win, minimum, thr=0.2):
        b = s.bbox(win, thr)
        if not b: rows.append({"item": name, "error": "not found"}); return
        ink = pct([s.l(x, y) for y in range(b[1], b[3]) for x in range(b[0], b[2])], 0.98)
        rows.append({"item": name, "min": minimum, "ratio": ratio(ink, s.ring((b[0] - S, b[1] - S, b[2] + S, b[3] + S))), "echo_cap": ratio(ink, 0.034)})
    bars_top = min(b[1] for b in bars)
    text("big number" if value is not None else "empty — (text2)", (100 * S, top + 55 * S, 302 * S, top + 135 * S), 3, 0.12)
    text("word" if value is not None else "prompt (legendText)", (16 * S, top + 135 * S, 386 * S, bars_top - 4 * S), 4.5)
    labels = (bottom + 4 * S, bottom + 22 * S)
    if value is not None:
        x0, _, x1, _ = bars[value]
        text(f"step number {value}, current (text1)", (x0, labels[0], x1, labels[1]), 4.5)
    m = 1 if value == 0 else 0
    text(f"step number {m} (iconMuted)", (bars[m][0], labels[0], bars[m][2], labels[1]), 4.5, 0.12)
    text("footnote (text2)", (16 * S, labels[1], 386 * S, labels[1] + 26 * S), 4.5, 0.12)
    text("close × (iconMuted)", (330 * S, top + 10 * S, 394 * S, top + 40 * S), 3, 0.12)
    return {"file": path.split("/")[-1], "sheet_top_pt": round(top / S, 1), "bar_bottom_pt": round(bottom / S, 1),
            "bar_width_pt": round((bars[0][2] - bars[0][0]) / S, 1), "pitch_pt": round((bars[1][0] - bars[0][0]) / S, 2), "items": rows}

if __name__ == "__main__":
    out = []
    for arg in sys.argv[1:]:
        path, _, v = arg.partition(":")
        out.append(measure(path, int(v) if v else None))
    print(json.dumps(out, indent=1))
