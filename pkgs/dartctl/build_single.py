#!/usr/bin/env python3
"""Generate dartctl.py - the whole project in one file.

Reads the modular sources and stitches them together:

    dartcore.py   protocol layer          -> kept as is
    macro.py      macro packets           -> CMD_MACRO_* constants renamed
    darti18n.py   translations           -> kept as is
    dartctl       CLI                     -> main() renamed cli_main()
    dartgui       GTK GUI                 -> main() renamed gui_main()

The GTK import is moved behind a lazy loader so the CLI works on machines
without PyGObject.
"""

from __future__ import annotations

import re
from pathlib import Path

HERE = Path(__file__).parent
OUT = HERE / "dartctl.py"


def body(path: Path) -> str:
    """Return a module's source without its shebang and module docstring."""
    text = path.read_text()
    text = re.sub(r"^#!.*\n", "", text)
    text = re.sub(r'^"""(?:[^"]|"(?!"")|""(?!"))*"""\n', "", text, count=1)
    # the future import may sit before or after the docstring
    text = re.sub(r"^from __future__ import annotations[^\n]*\n", "", text,
                  count=1, flags=re.M)
    return text.strip("\n")


def strip_main_guards(text: str) -> str:
    """Remove per-module `if __name__ == "__main__":` blocks."""
    return re.sub(
        r'\n?if __name__ == "__main__":\n(?:[ \t]+[^\n]*\n?)+\n?',
        "\n", text
    )


def strip_imports(text: str, modules: tuple[str, ...]) -> str:
    """Drop `from <module> import ...` blocks (single or parenthesised)."""
    for name in modules:
        text = re.sub(
            rf"^from {name} import \([^)]*\)\n", "", text, flags=re.M | re.S
        )
        text = re.sub(rf"^from {name} import .*\n", "", text, flags=re.M)
    return text


def lazy_gtk(text: str) -> str:
    """Replace the eager GTK import with a lazy loader."""
    eager = re.search(r"^try:\n    import gi\n.*?raise SystemExit\(3\)\n",
                      text, flags=re.M | re.S)
    if eager is None:
        raise SystemExit("could not find the GTK import block in dartgui")

    lazy = '''_Gtk = None
_Gdk = None
_GLib = None


class _NeedGtk:
    """Base whose attribute access loads GTK4 on first use.

    ``class DartWindow(_NeedGtk)`` with ``(Gtk.ApplicationWindow)`` appended
    at class-creation time is not possible, so the GUI classes inherit this and
    resolve their real base through the metaclass below.
    """

    @classmethod
    def _require(cls) -> None:
        _load_gtk()


def _load_gtk() -> None:
    """Import GTK4 on demand so the CLI works without PyGObject."""
    global _Gtk, _Gdk, _GLib
    if _Gtk is not None:
        return
    try:
        import gi

        gi.require_version("Gtk", "4.0")
        gi.require_version("Gdk", "4.0")
        from gi.repository import Gdk, GLib, Gtk
    except (ImportError, ValueError) as exc:
        print(
            "dartgui needs GTK4 and PyGObject.\\n"
            "On NixOS: programs.dartgui.enable = true;\\n"
            f"({exc})",
            file=sys.stderr,
        )
        raise SystemExit(3)
    _Gtk, _Gdk, _GLib = Gtk, Gdk, GLib


class _GtkNamespace:
    def __getattr__(self, name: str):
        _load_gtk()
        assert _Gtk is not None
        return getattr(_Gtk, name)


class _GdkNamespace(_GtkNamespace):
    def __getattr__(self, name: str):
        _load_gtk()
        assert _Gdk is not None
        return getattr(_Gdk, name)


class _GLibNamespace(_GtkNamespace):
    def __getattr__(self, name: str):
        _load_gtk()
        assert _GLib is not None
        return getattr(_GLib, name)


Gtk = _GtkNamespace()
Gdk = _GdkNamespace()
GLib = _GLibNamespace()


'''
    return text.replace(eager.group(0), lazy)


def rename_main(text: str, new_name: str) -> str:
    """Rename a module's `main` entry point (indented or not)."""
    return re.sub(r"^(\s*)def main\(argv", rf"\g<1>def {new_name}(argv",
                  text, flags=re.M)


HEADER = '''#!/usr/bin/env python3
"""dartctl - control a HyperX Pulsefire Dart from Linux (single-file build).

A userspace implementation of the HyperX NGENUITY HID protocol, so the mouse
can be configured without the Windows-only vendor software.

This file is generated from the modular sources by ``build_single.py``.
Edit those instead, then regenerate. Layout:

    protocol layer   constants, Dart (HID framing, queries, writes), helpers
    macros           0xD5 / 0xD6 packet construction (experimental)
    translations     English/Japanese strings in a plain and a cheerful voice
    CLI              ``dartctl`` subcommands
    GUI              GTK4 control panel (imported lazily; needs PyGObject)

Usage:
    dartctl.py info
    dartctl.py led --color ff0000 --save
    dartctl.py gui --lang ja --tone pompom

Verified against 03f0:068e (wireless dongle). Also matches the Kingston units
(0951:16e1 / 0951:16e2) and the wired HP variant (03f0:088e).

Protocol notes: PROTOCOL.md in the source repository.
"""

from __future__ import annotations

import argparse
import json
import os
import select
import sys
import threading
import time
from dataclasses import dataclass
from typing import Iterable, Optional, Sequence

# GTK is imported on demand so the CLI works without PyGObject.
_Gtk = None
_Gdk = None
_GLib = None


def _load_gtk() -> None:
    """Import GTK4 on demand."""
    global _Gtk, _Gdk, _GLib
    if _Gtk is not None:
        return
    try:
        import gi

        gi.require_version("Gtk", "4.0")
        gi.require_version("Gdk", "4.0")
        from gi.repository import Gdk, GLib, Gtk
    except (ImportError, ValueError) as exc:
        print(
            "dartctl gui needs GTK4 and PyGObject.\\n"
            f"({exc})",
            file=sys.stderr,
        )
        raise SystemExit(3)
    _Gtk, _Gdk, _GLib = Gtk, Gdk, GLib


class _LazyNamespace:
    """Resolves attributes against a GTK module loaded on first use."""

    _module = "_Gtk"

    def __getattr__(self, name: str):
        _load_gtk()
        return getattr(globals()[type(self)._module], name)


class _GtkNamespace(_LazyNamespace):
    _module = "_Gtk"


class _GdkNamespace(_LazyNamespace):
    _module = "_Gdk"


class _GLibNamespace(_LazyNamespace):
    _module = "_GLib"


Gtk = _GtkNamespace()
Gdk = _GdkNamespace()
GLib = _GLibNamespace()


'''

FOOTER = '''

# ==========================================================================
# entry point
# ==========================================================================


def main(argv: Optional[list[str]] = None) -> int:
    """Run the CLI, or the GUI when the first argument is 'gui'."""
    argv = list(sys.argv if argv is None else argv)

    # `gui` is a dartctl subcommand here; in the modular build the GUI has its
    # own executable.
    if len(argv) > 1 and argv[1] == "gui":
        _define_gui()
        return gui_main([argv[0], *argv[2:]])

    # argparse wants the arguments without the program name
    return cli_main(argv[1:])


if __name__ == "__main__":
    sys.exit(main())
'''


def _drop_lazy_block(text: str) -> str:
    """Remove the GUI module's lazy loader (the merged file has one)."""
    start = text.find("_Gtk = None")
    end = text.find("GLib = _GLibNamespace()")
    if start == -1 or end == -1:
        return text
    end += len("GLib = _GLibNamespace()")
    return text[:start] + text[end:]


def _indent_gui_into_function(text: str) -> str:
    """Move the GUI class definitions into _define_gui(), keeping gui_main out.

    _define_gui() is never executed unless the GUI is requested, so the CLI
    keeps working on machines without PyGObject.
    """
    marker = "def gui_main(argv"
    index = text.index(marker)
    head, tail = text[:index], text[index:]

    indented = "\n".join(
        ("    " + line) if line.strip() else line for line in head.split("\n")
    )
    # stdlib imports already live at module level
    indented = re.sub(
        r"(?:^ *import (?:sys|threading|time)\n)+", "", indented, flags=re.M
    )
    indented = re.sub(
        r"^ *from typing import Optional\n", "", indented, flags=re.M
    )
    indented = re.sub(r"(?:^ *\n){3,}", "\n\n", indented, flags=re.M)
    body = indented
    wrapper = (
        "_GUI_DEFINED = False\n\n\n"
        "def _define_gui() -> None:\n"
        '    """Define the GUI classes on first use. Requires GTK4."""\n'
        "    global _GUI_DEFINED\n"
        "    if _GUI_DEFINED:\n"
        "        return\n"
        "    _GUI_DEFINED = True\n\n"
    )
    export = (
        "\n    # expose the GUI classes to gui_main()\n"
        "    globals().update(locals())\n\n\n"
    )
    return wrapper + body.rstrip("\n") + export + tail


def main() -> int:
    core = body(HERE / "dartcore.py")
    macro = body(HERE / "macro.py")
    i18n = body(HERE / "darti18n.py")
    cli = body(HERE / "dartctl")
    gui = body(HERE / "dartgui")

    # macro.py re-declares the macro command constants that dartcore already
    # defines; PACKET_SIZE is identical in both, so drop the duplicate copy.
    macro = re.sub(r"^PACKET_SIZE = 64\n", "", macro, flags=re.M)
    macro = re.sub(r"^CMD_MACRO_ASSIGN = 0xD5\n", "", macro, flags=re.M)
    macro = re.sub(r"^CMD_MACRO_DATA = 0xD6\n", "", macro, flags=re.M)
    # dartcore exports the same values under different names
    macro = re.sub(r"\bPACKET_SIZE\b", "REPORT_SIZE", macro)
    macro = re.sub(r"\bCMD_MACRO_ASSIGN\b", "CMD_SET_MACRO_ASSIGN", macro)
    macro = re.sub(r"\bCMD_MACRO_DATA\b", "CMD_SET_MACRO_DATA", macro)

    i18n = strip_main_guards(i18n)
    cli = strip_main_guards(strip_imports(cli, ("dartcore", "macro")))
    gui = strip_main_guards(strip_imports(gui, ("dartcore", "darti18n")))
    # The modular GUI carries its own lazy loader; the merged file has one
    # already, so cut the duplicate before indenting.
    gui = lazy_gtk(gui)
    gui = _drop_lazy_block(gui)
    cli = rename_main(cli, "cli_main")
    gui = rename_main(gui, "gui_main")
    gui = _indent_gui_into_function(gui)

    parts = [
        HEADER,
        "# " + "-" * 74 + "\n# protocol layer\n# " + "-" * 74 + "\n\n" + core,
        "\n\n# " + "-" * 74 + "\n# macros (experimental)\n# " + "-" * 74 + "\n\n"
        + macro,
        "\n\n# " + "-" * 74 + "\n# translations\n# " + "-" * 74 + "\n\n"
        + i18n,
        "\n\n# " + "-" * 74 + "\n# CLI\n# " + "-" * 74 + "\n\n" + cli,
        "\n\n# " + "-" * 74 + "\n# GUI (GTK4)\n# " + "-" * 74 + "\n\n" + gui,
        FOOTER,
    ]
    OUT.write_text("".join(parts))
    OUT.chmod(0o755)
    print(f"wrote {OUT} ({len(OUT.read_text().splitlines())} lines)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
