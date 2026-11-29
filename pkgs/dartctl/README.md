# dartctl — HyperX Pulsefire Dart control for Linux

A complete, dependency-free implementation of the HyperX **NGENUITY** HID
protocol, so the mouse can be configured on Linux without the Windows-only
vendor software.

Recovered and verified against a **Pulsefire Dart wireless dongle
(`03f0:068e`)**. The same command set covers the Kingston-branded units
(`0951:16e1` / `0951:16e2`) and the wired HP variant (`03f0:088e`).

Full byte-level documentation with evidence: **[PROTOCOL.md](PROTOCOL.md)**.

| File | Purpose |
|---|---|
| `dartcore.py` | protocol layer (HID framing, packets, parsers) |
| `dartctl` | command-line interface |
| `dartgui` | GTK4 control panel |
| `darti18n.py` | English/Japanese strings, plain and cheerful voices |
| `macro.py` | macro packet construction (experimental) |
| `package.nix` / `package-gui.nix` | Nix derivations |

---

## Feature coverage

| Feature | Status |
|---|---|
| Device info (name, USB IDs, firmware) | verified |
| Battery percentage and charging state | verified |
| LED colour / brightness / effect / speed | verified |
| LED zones (logo, scroll wheel) independently | verified |
| DPI profile values (50–16000) | verified |
| DPI enable mask and active profile | verified |
| Button remapping (mouse / media / keyboard / DPI) | verified |
| Polling rate 125 / 250 / 500 / 1000 Hz | written, not readable back |
| Save to on-board memory (`0xDE`) | verified |
| Low-power warning threshold | written, not readable back |
| DPI profile colours | write-only |
| Macros | implemented, **unverified on hardware** |
| Event decoding (button presses, sleep/wake, battery) | documented, not surfaced in the CLI |

---

## Requirements

* Linux with `hidraw`
* Python 3.8+ — standard library only, nothing to install

### Device permissions

`/dev/hidraw*` is root-only by default. Install a udev rule:

```
# /etc/udev/rules.d/99-hyperx-pulsefire-dart.rules
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="03f0", ATTRS{idProduct}=="068e", GROUP="users", MODE="0660", TAG+="uaccess"
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="03f0", ATTRS{idProduct}=="088e", GROUP="users", MODE="0660", TAG+="uaccess"
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="0951", ATTRS{idProduct}=="16e1", GROUP="users", MODE="0660", TAG+="uaccess"
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="0951", ATTRS{idProduct}=="16e2", GROUP="users", MODE="0660", TAG+="uaccess"
```

```bash
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=hidraw --action=change
```

`TAG+="uaccess"` alone is not enough here: logind does not classify this vendor
collection as an input device, so the explicit `GROUP`/`MODE` is what actually
grants access.

On NixOS use `programs.dartctl.enable = true;` from `dartctl.nix`, which ships
the same rules as `services.udev.extraRules`.

---

## Usage

**The mouse must be awake.** The dongle answers even while the mouse sleeps, but
with a "not available" marker. `dartctl` detects that and tells you, instead of
printing meaningless values.

```bash
./dartctl wake          # block until the mouse answers
./dartctl info          # battery, DPI table, LED state
```

### LEDs

```bash
./dartctl led --color ff0000                         # both zones, red
./dartctl led --zone logo --color 00aaff
./dartctl led --zone wheel --effect breathing --color 8000ff --speed 30
./dartctl led --effect spectrum --brightness 40
./dartctl led-off
./dartctl led --color 00ff00 --save                  # persist to flash
```

Zones: `logo`, `wheel`, `both`.
Effects: `static`, `spectrum`, `spectrum-alt`, `breathing`, `reactive`.

`--speed` is 0–100 with **higher = faster**. The protocol itself stores the
inverse (`0x00` fastest, `0x64` slowest) and `dartctl` converts.

### DPI

```bash
./dartctl dpi list
./dartctl dpi set 3 1600        # profile 3 -> 1600 dpi
./dartctl dpi active 3
./dartctl dpi enable --mask 0x1f    # enable all five profiles
./dartctl dpi color 2 ff8800        # write-only
```

Profiles are numbered **1–5**. `dpi set` enables the profile first if needed,
because the firmware **silently drops writes to disabled profiles**.

### Buttons

```bash
./dartctl buttons list
./dartctl buttons set forward media next
./dartctl buttons set back keyboard 0x04
./dartctl buttons set dpi dpi toggle
./dartctl buttons set right mouse middle
```

Buttons: `left`, `right`, `middle`, `forward`, `back`, `dpi`.

Functions: mouse buttons; media keys `play` `stop` `prev` `next` `mute`
`volup` `voldown`; DPI actions `toggle` `cycle-up` `cycle-down` `cycle`;
`disabled`; or a numeric HID keyboard usage id.

> A factory-fresh unit reports every button as `01 01 01`. Read that as a
> placeholder, not as the effective mapping.

### Macros (experimental)

```bash
./dartctl macro middle key:0x04 delay:100 key:0x05
./dartctl macro back key:0x04 --modifiers lctrl
./dartctl macro forward mouse:left delay:250
```

The packet geometry follows the public NGENUITY notes but has **not been
confirmed on this unit**. Treat it as a starting point for further research;
`dartctl raw` exists for exactly that.

### Polling rate

```bash
./dartctl polling 1000 --save
```

The device accepts the command without complaint but never reports the current
rate back, so the change cannot be verified over HID.

### Persistence

Writes take effect immediately but live in RAM. Without `--save` they are lost
when the mouse sleeps or the dongle is re-plugged.

```bash
./dartctl save
```

### Raw packets

```bash
./dartctl raw "d2 20 00 08 ff 00 00 ff 00 00 64 00"     # set both zones red
./dartctl raw "52" --read 32                            # query LED state
```


---

## GUI

`dartgui` is a native **GTK4** control panel. It is built for Wayland (tested on
Hyprland) and needs no XWayland.

```
┌─ Pulsefire Dart setup ─── wireless ── EN ▾  pompom ▾ ──┐
│ [reload]                                                │
│  how it's doing │ lights │ DPI │ buttons                │
│                                                         │
│  about the mouse        battery                         │
│  name  HyperX Pulse…    ████████████████░░░░  69%       │
│  USB   03f0:088e                                        │
│  fw    1.1.1.0          keep it                         │
│  dev   /dev/hidraw5     [Save it in the mouse]          │
└─────────────────────────────────────────────────────────┘
```

### Pages

| Page | Contents |
|---|---|
| Status | name, USB ID, firmware, device path, battery bar, save button |
| Lighting | per-zone effect, preset colours + colour picker, brightness, speed, "apply to both" |
| DPI | five profiles with enable checkboxes, DPI spin buttons, activate buttons, polling rate |
| Buttons | per-button function dropdown (mouse / media / DPI) with an explicit Apply |

Every write happens off the GTK main loop on a worker thread, so the window
never freezes while the mouse acknowledges a packet.

### Language and voice

Two independent selectors in the header bar, remembered in
`~/.config/dartgui/settings.json`:

| Language | Voice | Example |
|---|---|---|
| English | plain | "Write to on-board memory" |
| English | pompom | "Save it in the mouse" |
| 日本語 | plain | 「マウスに書き込む」 |
| 日本語 | pompom | 「マウスに おぼえさせる」 |

`pompom` is a cheerful, casual voice for users who would rather the app talked
like a friendly helper than a config utility. Switching either selector
rebuilds the window in place and keeps the values already loaded.

### Running

```bash
dartgui                                  # defaults from settings.json
dartgui --lang ja --tone pompom           # Japanese, cheerful
dartgui --page lighting                   # start on a specific page
dartgui --lang en --tone plain --page dpi
```

### Launcher integration

The package ships its own desktop entry and icon, so `dartgui` appears in any
XDG launcher (wofi, rofi, fuzzel, Quickshell, GNOME, KDE) once installed:

```
share/applications/dartgui.desktop
share/icons/hicolor/scalable/apps/dartgui.svg
```

Search terms: `mouse`, `hyperx`, `pulsefire`, `dart`, `dpi`, `rgb`, `led`
(and the Japanese equivalents). `StartupWMClass` is set so the compositor
groups the window with the launcher entry instead of showing a blank name.

For a per-user install without NixOS:

```bash
./install-user.sh
```

### Building

```bash
nix-build -E 'with import <nixpkgs> {}; callPackage ./package-gui.nix {}'
```

The derivation wraps the script with the GTK4 typelib and library paths. Note
that `pango` and `glib` must be referenced through their `out` output — the bare
attribute resolves to `bin`, which ships no typelibs and produces
`Typelib file for namespace 'PangoCairo' not found`.

---

## NixOS

```nix
imports = [ ./dartctl.nix ];
programs.dartctl.enable = true;   # installs the CLI + udev rules
```

Build standalone:

```bash
nix-build -E 'with import <nixpkgs> {}; callPackage ./package.nix {}'
```

---

## Tests

```bash
python3 run_tests.py
```

**118 tests** across seven suites:

| Suite | Covers |
|---|---|
| `test_dartctl.py` (33) | packet layout and response parsing, pinned to byte images captured from the device |
| `test_cli.py` (21) | argument handling for every subcommand |
| `test_macro.py` (16) | macro row/packet construction and round-tripping |
| `test_i18n.py` (20) | every language/voice combination is complete, tones really differ, persistence |
| `test_gui.py` (10) | selector wiring and signal-handler signatures |
| `test_contract.py` (8) | GUI/CLI call sites match the `Dart` signature |
| `test_gui_live.py` (9) | real GTK widgets: swatch clicks, sliders, effects emit the right packets |

`test_gui_live.py` needs the GTK4 environment from the built package:

```bash
source /tmp/opencode/env.sh && $PYBIN test_gui_live.py
```

### A note on the zone selector

The firmware **ignores `0x20` ("both zones")** on this model. Sending it is
silently dropped, which looks exactly like "the colour never changes". `dartcore`
therefore expands `LED_BOTH` into two single-zone writes, and `set_led_zone`
rejects `0x20` outright. Verified on hardware:

```
red   logo=(255,0,0) wheel=(255,0,0)  OK
green logo=(0,255,0) wheel=(0,255,0)  OK
blue  logo=(0,0,255) wheel=(0,0,255)  OK
white logo=(255,255,255) wheel=(255,255,255)  OK
```

---

## How the protocol was recovered

The command set is publicly documented for the Kingston IDs, but this
implementation is based on direct measurement of `03f0:068e`. Six findings
differ from, or go beyond, the older public notes:

1. **The reply length byte is at offset `0x03`**, and a sleeping mouse is
   signalled by `bytes[2:4] == 02 ec` — not by a timeout. Treating that marker as
   real data silently produced wrong values (this happened during the work).
2. **The LED effect is two bytes: class then variant**, read as
   `(class << 4) | variant`. The public notes describe a 16-bit
   little-endian value.
3. **Each LED zone block is 10 bytes**, so the wheel block starts at `0x0E`,
   not `0x0B`.
4. **The DPI enable mask uses direct bit order** (bit 0 = profile 1), the
   reverse of what the public notes claim.
5. **DPI writes to a disabled profile are dropped by the firmware** in silence.
6. **The host cannot wake the mouse.** Sending writes and polling does not bring
   `present` back to 1; only physically moving or switching on the mouse does.

Evidence for each is in [PROTOCOL.md](PROTOCOL.md).

---

## Limitations

* Macros are unverified on hardware.
* DPI profile colours can be written but are never reported back.
* The polling rate cannot be read back.
* Unsolicited event packets (`0xFF …`) are documented but not decoded by the
  CLI.
