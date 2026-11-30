"""Contrast on the inner-screen captures (background-spec.md §12 and §15.8).

Reads an exported xcresult attachments folder: `<name>.png` screenshots with a `<name>.json` frame list from
GHealthUITests.testInnerScreensEchoTour. For each labelled element it compares the element's ink (the 98th-percentile
luminance inside its frame) with the 99th-percentile luminance of the ground in a 2 pt ring around the frame. Ring
pixels brighter than 0.1 are other ink (a neighbour's text, a bar), not ground, and are left out. Text needs 4.5:1;
frames 22 pt or taller (score numbers, headings) and icons need 3:1.

"Any scroll" puts each ink over the brightest ground the echo allows, its 0.034 cap: GoopSceneTests found the worst card
ground over the echo's peak (35% veil and full sheen) at 0.0333, under the cap. It assumes the ink itself is opaque, so it
doesn't apply to items drawn at reduced opacity (stale values, zero-minute zone rows); those count at rest only.
Classic's background scrolls under nothing new, so it gets no any-scroll figure.

The red Recovery ring is measured on its own: red ink against the 99th-percentile ground within 6 pt of the arc,
leaving out the ring's own track.

Usage: python3 -I inner_contrast.py <export folder> [--json out.json]
"""

import json
import pathlib
import struct
import sys
import zlib

ECHO_CAP = 0.034
RING_TRACK = (0x34, 0x3C, 0x42)  # Goop.Color.ringTrack
STATIC_TEXT, IMAGE, BUTTON = 48, 43, 9  # XCUIElement.ElementType raw values
LINEAR = [(v / 255 / 12.92) if v / 255 <= 0.04045 else ((v / 255 + 0.055) / 1.055) ** 2.4 for v in range(256)]


def read_png(path):
    data = path.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", path
    pos, idat, width = 8, b"", 0
    while pos < len(data):
        length, kind = struct.unpack(">I4s", data[pos:pos + 8])
        chunk = data[pos + 8:pos + 8 + length]
        if kind == b"IHDR":
            width, height, depth, colour, _, _, interlace = struct.unpack(">IIBBBBB", chunk)
            assert depth == 8 and interlace == 0 and colour in (2, 6), (path, depth, colour)
            channels = 3 if colour == 2 else 4
        elif kind == b"IDAT":
            idat += chunk
        pos += 12 + length
    raw = zlib.decompress(idat)
    stride = width * channels
    rows, prev, i = [], bytearray(stride), 0
    for _ in range(height):
        kind, line = raw[i], bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        for x in range(stride):
            a = line[x - channels] if x >= channels else 0
            b = prev[x]
            c = prev[x - channels] if x >= channels else 0
            if kind == 1:
                line[x] = (line[x] + a) & 255
            elif kind == 2:
                line[x] = (line[x] + b) & 255
            elif kind == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif kind == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(line)
        prev = line
    return width, height, channels, rows


def lum(px):
    return 0.2126 * LINEAR[px[0]] + 0.7152 * LINEAR[px[1]] + 0.0722 * LINEAR[px[2]]


def pixel(image, x, y):
    width, height, channels, rows = image
    x = min(width - 1, max(0, x))
    y = min(height - 1, max(0, y))
    o = x * channels
    return rows[y][o:o + 3]


def percentile(values, q):
    if not values:
        return None
    values = sorted(values)
    return values[min(len(values) - 1, int(len(values) * q))]


def ratio(a, b):
    hi, lo = max(a, b), min(a, b)
    return (hi + 0.05) / (lo + 0.05)


def measure(image, scale, item):
    x0, y0 = int(item["x"] * scale), int(item["y"] * scale)
    x1, y1 = int((item["x"] + item["w"]) * scale), int((item["y"] + item["h"]) * scale)
    if x1 - x0 < 3 or y1 - y0 < 3:
        return None
    step = max(1, int(scale / 2))
    inside = [lum(pixel(image, x, y)) for y in range(y0, y1, step) for x in range(x0, x1, step)]
    margin = int(2 * scale)
    ring = []
    for y in range(y0 - margin, y1 + margin, step):
        for x in range(x0 - margin, x1 + margin, step):
            if x0 <= x < x1 and y0 <= y < y1:
                continue
            value = lum(pixel(image, x, y))
            if value <= 0.1:
                ring.append(value)
    ground = percentile(ring, 0.99)
    ink = percentile(inside, 0.995)
    if ground is None or ink is None or ink <= ground:
        return None
    return ink, ground


def red_ring(image):
    width, height, channels, rows = image
    reds = []
    for y in range(0, height // 2, 2):
        for x in range(0, width, 2):
            r, g, b = pixel(image, x, y)
            if r > 200 and g < 60 and b < 90:
                reds.append((x, y))
    if len(reds) < 200:
        return None
    red_lum = percentile([lum(pixel(image, x, y)) for x, y in reds], 0.5)
    reach = 18  # 6 pt at 3x
    xs, ys = [p[0] for p in reds], [p[1] for p in reds]
    near = []
    redset = set(reds)
    for y in range(max(0, min(ys) - reach), min(height, max(ys) + reach), 3):
        for x in range(max(0, min(xs) - reach), min(width, max(xs) + reach), 3):
            if (x - x % 2, y - y % 2) in redset:
                continue
            px = pixel(image, x, y)
            if all(abs(px[i] - RING_TRACK[i]) <= 10 for i in range(3)):
                continue  # the ring's own track is part of the ring, not its ground
            value = lum(px)
            if value <= 0.1:
                near.append(value)
    ground = percentile(near, 0.99)
    return None if ground is None else (red_lum, ground)


def elements(name, folder):
    """Every on-screen text and icon in one capture, with its ink and ground luminance."""
    meta = json.loads((folder / (name + ".json")).read_text())
    image = read_png(folder / (name + ".png"))
    scale = image[0] / meta["width"]
    out = {}
    for item in meta["items"]:
        if item["type"] not in (STATIC_TEXT, IMAGE) or not (item["label"] or item["id"]):
            continue
        if item["y"] < 54 or item["y"] + item["h"] > meta["height"] - 100 or item["x"] < 0 or item["x"] + item["w"] > meta["width"]:
            continue
        got = measure(image, scale, item)
        if got is None:
            continue
        target = 3.0 if item["h"] >= 22 or item["type"] == IMAGE else 4.5
        key = (item["label"] or item["id"])[:48]
        out.setdefault(key, (got[0], got[1], target))
    return out, red_ring(image)


def main():
    folder = pathlib.Path(sys.argv[1])
    out = sys.argv[sys.argv.index("--json") + 1] if "--json" in sys.argv else None
    names = sorted(f.stem for f in folder.glob("inner-*.json") if f.with_suffix(".png").exists())
    classic = {}
    for name in names:
        if name.startswith("inner-classic-"):
            classic[name.removeprefix("inner-classic-")], _ = elements(name, folder)
    report = []
    for name in names:
        parts = name.split("-")
        style, screen = parts[1], "-".join(parts[2:])
        base_screen = screen.split("-", 1)[1] if screen.split("-")[0] in ("low", "nodata", "stale", "rt") else screen
        items, red = elements(name, folder)
        baseline = classic.get(base_screen, {})
        row = {"capture": name, "cells": [], "classic_gaps": []}
        for key, (ink, ground, target) in items.items():
            rest = ratio(ink, ground)
            scroll = None if style == "classic" else ratio(ink, max(ground, ECHO_CAP))
            base = baseline.get(key)
            base_rest = ratio(base[0], base[1]) if base else None
            kind = "big" if target == 3.0 else "text"
            if base_rest is not None and base_rest < target:
                row["classic_gaps"].append({"item": key, "classic": round(base_rest, 2), "here": round(rest, 2), "target": target})
                continue
            row["cells"].append({"item": key, "kind": kind, "rest": round(rest, 2),
                                 "scroll": None if scroll is None else round(scroll, 2), "target": target,
                                 "classic": None if base_rest is None else round(base_rest, 2)})
        if red:
            row["red"] = {"rest": round(ratio(*red), 2),
                          "scroll": None if style == "classic" else round(ratio(red[0], max(red[1], ECHO_CAP)), 2)}
        report.append(row)
    under = 0
    for row in report:
        worst = {}
        for cell in row["cells"]:
            for column in ("rest", "scroll"):
                value = cell[column]
                if value is None:
                    continue
                key = (cell["kind"], column)
                if key not in worst or value < worst[key][0]:
                    worst[key] = (value, cell["item"], cell["target"])
        line = []
        for (kind, column), (value, item, target) in sorted(worst.items()):
            flag = " UNDER" if value < target else ""
            under += bool(flag)
            line.append(f"{kind} {column} {value} ({item}){flag}")
        if "red" in row:
            line.append(f"red {row['red']}")
        print(f"{row['capture']}: " + "; ".join(line))
    if out:
        pathlib.Path(out).write_text(json.dumps(report, indent=1))
    print(f"{len(report)} captures, {under} worst cells under target (items that are under target on Classic too are listed apart)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
