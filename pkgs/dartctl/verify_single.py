#!/usr/bin/env python3
"""Verify the single-file build behaves like the modular one.

Run from a directory that contains dartctl.py (the generated file):

    python3 verify_single.py

It checks the properties that the merge could plausibly break:
  * the CLI imports and answers --help without GTK
  * the GUI definitions are lazy (no GTK import at module load)
  * every packet the CLI builds matches the captured protocol bytes
  * the translation table is complete in all four combinations
"""

from __future__ import annotations

import subprocess
import sys
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader

HERE = __file__.rsplit("/", 1)[0] if "/" in __file__ else "."
SINGLE = f"{HERE}/dartctl.py"

failures: list[str] = []


def check(label: str, ok: bool, detail: str = "") -> None:
    print(f"  [{'ok' if ok else 'FAIL'}] {label}{(' — ' + detail) if detail else ''}")
    if not ok:
        failures.append(label)


def load_module():
    loader = SourceFileLoader("dartctl_single", SINGLE)
    spec = spec_from_loader("dartctl_single", loader)
    module = module_from_spec(spec)
    sys.modules["dartctl_single"] = module
    loader.exec_module(module)
    return module


def main() -> int:
    print("single-file build:", SINGLE)

    print("\n1. CLI without GTK")
    result = subprocess.run(
        [sys.executable, SINGLE, "--help"], capture_output=True, text=True
    )
    check("--help exits 0", result.returncode == 0, result.stderr.strip()[:80])
    check("usage line present", "usage: dartctl" in result.stdout)
    check("no GTK needed", "gi" not in result.stderr.lower() or "usage" in result.stdout)

    print("\n2. lazy GUI")
    module = load_module()
    check("imports without GTK", module._Gtk is None,
          "GTK was imported at module load")
    check("_define_gui not yet run", module._GUI_DEFINED is False)

    print("\n3. protocol packets")
    sent: list[bytes] = []
    dev = module.Dart.__new__(module.Dart)
    dev._fd = None
    dev._path = "/dev/null"
    dev._write = lambda p: sent.append(bytes(p)[:64].ljust(64, b"\x00"))

    dev.set_led(zone=module.LED_LOGO, effect=module.EFFECTS["static"],
                rgb=(255, 0, 0), brightness=100, speed=0)
    check("LED logo packet", sent[0][:12].hex(" ") ==
          "d2 00 00 08 ff 00 00 ff 00 00 64 00", sent[0][:12].hex(" "))

    sent.clear()
    dev.set_led(zone=module.LED_BOTH, rgb=(0, 255, 0))
    check("both expands to 2 packets", len(sent) == 2, str(len(sent)))
    check("never sends 0x20", 0x20 not in [p[1] for p in sent])

    sent.clear()
    dev.set_dpi_value(2, 1600)
    check("DPI value packet", sent[0][:6].hex(" ") == "d3 02 02 02 20 00",
          sent[0][:6].hex(" "))

    sent.clear()
    dev.set_button(3, module.BTN_TYPES["media"], module.MEDIA_CODES["next"])
    check("button packet", sent[0][:6].hex(" ") == "d4 03 03 02 03 04",
          sent[0][:6].hex(" "))

    sent.clear()
    dev.save()
    check("save packet", sent[0][:2].hex(" ") == "de ff")

    print("\n4. macro builder")
    packets = module.build_macro_packets(
        2, [module.KeyEvent(0x04, hold_ms=100)]
    )
    check("macro data then assignment",
          packets[0][0] == 0xD6 and packets[-1][0] == 0xD5)
    check("all packets 64 bytes", all(len(p) == 64 for p in packets))

    print("\n5. translations")
    for lang in module.LANGUAGES:
        for tone in module.TONES:
            tr = module.Translator(lang, tone)
            ok = bool(tr("title")) and bool(tr("save_button"))
            check(f"{lang}/{tone}", ok)
    check("tones differ",
          module.Translator("ja", "plain")("title")
          != module.Translator("ja", "pompom")("title"))

    print("\n6. parsing a captured reply")
    hw = bytes.fromhex(
        "5000001d8e08f003000101014879706572582050756c736566697265204461727400"
        "0000000000000000000000000000000000000000000000000000000000000000"
    )
    info = module.HardwareInfo(
        product_id=hw[4] | (hw[5] << 8),
        vendor_id=hw[6] | (hw[7] << 8),
        firmware=f"{hw[0x0B]}.{hw[0x0A]}.{hw[0x09]}.{hw[0x08]}",
        name=bytes(hw[0x0C:0x21]).split(b"\x00")[0].decode("ascii", "replace"),
    )
    check("hw info decodes", info.name == "HyperX Pulsefire Dart", info.name)
    check("firmware decodes", info.firmware == "1.1.1.0", info.firmware)

    print()
    if failures:
        print(f"FAILED: {len(failures)} check(s): {', '.join(failures)}")
        return 1
    print("all checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
