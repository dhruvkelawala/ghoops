import pathlib
import plistlib
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest


def font_bytes(postscript, variable=False):
    """A minimal sfnt holding a name table (ID 6) and, for a variable font, an fvar table."""
    text = postscript.encode("utf-16-be")
    name = struct.pack(">HHH", 0, 1, 18) + struct.pack(">HHHHHH", 3, 1, 0x409, 6, len(text), 0) + text
    tables = {"name": name, **({"fvar": b"\0" * 16} if variable else {})}
    offset = 12 + 16 * len(tables)
    header = struct.pack(">IHHHH", 0x00010000, len(tables), 0, 0, 0)
    records, body = b"", b""
    for tag, data in sorted(tables.items()):
        records += struct.pack(">4sIII", tag.encode(), 0, offset + len(body), len(data))
        body += data
    return header + records + body


class WidgetFontsTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = pathlib.Path(self.temp.name)
        (self.root / "scripts").mkdir()
        shutil.copyfile(pathlib.Path(__file__).with_name("widget_fonts.py"), self.root / "scripts/widget_fonts.py")
        self.write("ios/Shared/Goop/GoopTokens.swift", "\n".join([
            "case .valueMid: GoopTextStyle(size: 17, weight: 750, sofia: true)",
            "case .labelCard: GoopTextStyle(size: 12.5, weight: 750, sofia: false, tracking: 0.1)",
            "case .body: GoopTextStyle(size: 15, sofia: false)",
        ]))
        self.write("ios/Shared/Goop/GoopFont.swift", '#if GHOOPS_WIDGET_EXTENSION\nCTFontCreateWithName("NunitoSansWidget-W\\(Int(weight))" as CFString, size, nil)\n#endif\n')
        self.write("ios/project.yml", "targets:\n  GHealthWidgets:\n    settings:\n      base:\n        SWIFT_ACTIVE_COMPILATION_CONDITIONS: \"$(inherited) GHOOPS_WIDGET_EXTENSION\"\n  GHealthUITests:\n    type: bundle.ui-testing\n")
        self.plist(["NunitoSansWidget-W550.ttf", "NunitoSansWidget-W750.ttf"])
        for weight in (550, 750):
            self.font(weight)

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def plist(self, fonts):
        path = self.root / "ios/GHealthWidgets/Info.plist"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(plistlib.dumps({"UIAppFonts": ["SofiaSansCondensed-Variable.ttf", *fonts]}))

    def font(self, weight, postscript=None, variable=False):
        path = self.root / f"ios/GHealthWidgets/Fonts/NunitoSansWidget-W{weight}.ttf"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(font_bytes(postscript or f"NunitoSansWidget-W{weight}", variable))

    def run_check(self):
        result = subprocess.run([sys.executable, "-I", str(self.root / "scripts/widget_fonts.py"), "check"], capture_output=True, text=True)
        self.assertEqual(result.stderr, "")
        return result.returncode, result.stdout

    def test_clean_tree_passes(self):
        self.assertEqual(self.run_check(), (0, "widget fonts ok: Nunito weights 550, 750\n"))

    def test_new_nunito_weight_needs_a_static_font(self):
        self.write("ios/Shared/Goop/GoopLogo.swift", "Text(\"g\").font(Font(GoopFont.nunito(size, weight: 650)))")
        code, output = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("NunitoSansWidget-W650.ttf: missing for Nunito weight 650", output)

    def test_variable_font_fails(self):
        self.font(750, variable=True)
        code, output = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("W750.ttf: is a variable font", output)

    def test_wrong_postscript_name_fails(self):
        self.font(550, postscript="NunitoSans-12ptExtraLight")
        code, output = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("PostScript name is 'NunitoSans-12ptExtraLight'", output)

    def test_font_missing_from_ui_app_fonts_fails(self):
        self.plist(["NunitoSansWidget-W550.ttf"])
        code, output = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("UIAppFonts does not list NunitoSansWidget-W750.ttf", output)

    def test_unused_font_fails(self):
        self.font(900)
        code, output = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("NunitoSansWidget-W900.ttf: no Nunito style uses this weight", output)

    def test_extension_must_set_the_flag(self):
        self.write("ios/project.yml", "targets:\n  GHealthWidgets:\n    type: app-extension\n  GHealthUITests:\n    settings: GHOOPS_WIDGET_EXTENSION\n")
        code, output = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("GHealthWidgets does not set GHOOPS_WIDGET_EXTENSION", output)

    def test_goop_font_must_use_the_static_fonts(self):
        self.write("ios/Shared/Goop/GoopFont.swift", 'make("NunitoSans-12ptExtraLight", size: size, axes: axes)\n')
        code, output = self.run_check()
        self.assertEqual(code, 1)
        self.assertIn("GoopFont.nunito does not use the static fonts", output)


if __name__ == "__main__":
    unittest.main()
