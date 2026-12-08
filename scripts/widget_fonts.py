"""Static Nunito Sans fonts for the widget extension.

WidgetKit archives a widget's views and draws them in another process. That process
fits a variable Nunito Sans instance into less width than it draws it with, so every
Nunito label in a widget, Lock Screen accessory or Live Activity ends in "…". Sofia
Sans Condensed (one axis) draws correctly. The extension therefore draws Nunito from
static instances, one file per weight (`GoopFont.nunito` under GHOOPS_WIDGET_EXTENSION).

  check     every Nunito weight the extension can ask for has a static font that is
            listed in the extension's UIAppFonts (stdlib only; part of make check)
  generate  writes the static fonts from the variable font; needs fontTools:
            uv run --with fonttools==4.69.1 python -I scripts/widget_fonts.py generate
"""

import pathlib
import plistlib
import re
import struct
import sys

VARIABLE = "ios/Shared/Fonts/NunitoSans-Variable.ttf"
FONTS = "ios/GHealthWidgets/Fonts"
PLIST = "ios/GHealthWidgets/Info.plist"
PROJECT = "ios/project.yml"
GOOP_FONT = "ios/Shared/Goop/GoopFont.swift"
TOKENS = "ios/Shared/Goop/GoopTokens.swift"
FLAG = "GHOOPS_WIDGET_EXTENSION"
DEFAULT_WEIGHT = 550  # GoopTextStyle's default
AXES = {"wdth": 100, "opsz": 12, "YTLC": 500}  # GoopFont.nunito's fixed axes


def postscript_name(weight):
    return f"NunitoSansWidget-W{weight}"


def weights(root):
    """Nunito weights the extension can ask for: the tokens' Nunito styles and literal GoopFont.nunito calls."""
    found = set()
    for line in (root / TOKENS).read_text().splitlines():
        for call in re.finditer(r"GoopTextStyle\(([^)]*)\)", line):
            if "sofia: true" not in call[1]:
                weight = re.search(r"weight: ([0-9]+)", call[1])
                found.add(int(weight[1]) if weight else DEFAULT_WEIGHT)
    for folder in ("ios/Shared", "ios/GHealthWidgets"):
        for path in sorted((root / folder).rglob("*.swift")):
            found.update(int(match) for match in re.findall(r"nunito\([^)]*weight: ([0-9]+)\)", path.read_text()))
    return found


def sfnt_tables(data):
    count = struct.unpack_from(">H", data, 4)[0]
    tables = {}
    for index in range(count):
        tag, _, offset, length = struct.unpack_from(">4sIII", data, 12 + 16 * index)
        tables[tag.decode("latin-1")] = data[offset:offset + length]
    return tables


def name_record(table, name_id):
    _, count, strings = struct.unpack_from(">HHH", table, 0)
    for index in range(count):
        platform, _, _, record, length, offset = struct.unpack_from(">HHHHHH", table, 6 + 12 * index)
        if record == name_id:
            raw = table[strings + offset:strings + offset + length]
            return raw.decode("utf-16-be") if platform in (0, 3) else raw.decode("latin-1")
    return None


def check(root):
    errors = []
    needed = weights(root)
    if not needed:
        errors.append(f"{TOKENS}: no Nunito styles found")
    files = {path.name for path in (root / FONTS).glob("*.ttf")} if (root / FONTS).is_dir() else set()
    listed = set(plistlib.loads((root / PLIST).read_bytes()).get("UIAppFonts", []))
    for weight in sorted(needed):
        name = postscript_name(weight)
        path = root / FONTS / f"{name}.ttf"
        if not path.exists():
            errors.append(f"{FONTS}/{name}.ttf: missing for Nunito weight {weight}; run generate")
            continue
        try:
            tables = sfnt_tables(path.read_bytes())
            actual = name_record(tables["name"], 6)
        except (KeyError, struct.error, UnicodeDecodeError) as error:
            errors.append(f"{FONTS}/{name}.ttf: unreadable font ({error!r})")
            continue
        if "fvar" in tables:
            errors.append(f"{FONTS}/{name}.ttf: is a variable font; widgets need a static instance")
        if actual != name:
            errors.append(f"{FONTS}/{name}.ttf: PostScript name is {actual!r}, expected {name!r}")
        if path.name not in listed:
            errors.append(f"{PLIST}: UIAppFonts does not list {path.name}")
    for extra in sorted(files - {f"{postscript_name(weight)}.ttf" for weight in needed}):
        errors.append(f"{FONTS}/{extra}: no Nunito style uses this weight; remove it and its UIAppFonts entry")
    target = re.search(r"^  GHealthWidgets:\n((?:    .*\n|\s*\n)*)", (root / PROJECT).read_text(), re.M)
    if not target or FLAG not in target[1]:
        errors.append(f"{PROJECT}: GHealthWidgets does not set {FLAG}")
    source = (root / GOOP_FONT).read_text()
    if f"#if {FLAG}" not in source or "NunitoSansWidget-W" not in source:
        errors.append(f"{GOOP_FONT}: GoopFont.nunito does not use the static fonts under {FLAG}")
    if errors:
        print("\n".join(errors))
        return 1
    print(f"widget fonts ok: Nunito weights {', '.join(str(weight) for weight in sorted(needed))}")
    return 0


def generate(root):
    from fontTools.ttLib import TTFont
    from fontTools.varLib import instancer

    (root / FONTS).mkdir(parents=True, exist_ok=True)
    for weight in sorted(weights(root)):
        font = instancer.instantiateVariableFont(TTFont(root / VARIABLE), {"wght": weight, **AXES})
        name = postscript_name(weight)
        family, style = "Nunito Sans Widget", f"W{weight}"
        table = font["name"]
        for name_id in (1, 2, 3, 4, 6, 16, 17, 21, 22, 25):
            table.removeNames(nameID=name_id)
        for name_id, text in ((1, family), (2, style), (3, f"{name};static instance"), (4, f"{family} {style}"), (6, name)):
            table.setName(text, name_id, 3, 1, 0x409)
        font["OS/2"].usWeightClass = weight
        if "STAT" in font:
            del font["STAT"]
        font.recalcTimestamp = False
        font.save(root / FONTS / f"{name}.ttf")
        print(f"{FONTS}/{name}.ttf")
    return check(root)


def main(argv):
    root = pathlib.Path(__file__).resolve().parent.parent
    if argv[1:] == ["check"]:
        return check(root)
    if argv[1:] == ["generate"]:
        return generate(root)
    print("usage: widget_fonts.py check|generate")
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
