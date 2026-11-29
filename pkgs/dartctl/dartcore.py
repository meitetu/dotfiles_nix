#!/usr/bin/env python3
"""dartcore - HyperX Pulsefire Dart NGENUITY protocol layer.

Shares the protocol layer between the dartctl CLI and the GTK4 GUI.
Contains no CLI or UI code.

Verified against 03f0:068e (wireless dongle). Also matches the USB IDs used by
the Kingston-branded units (0951:16e1 / 0951:16e2) and the wired HP variant
(03f0:088e), whose protocol is identical.
"""

from __future__ import annotations

import argparse
import os
import select
import sys
import time
from dataclasses import dataclass
from typing import Optional, Sequence

# --------------------------------------------------------------------------
# constants
# --------------------------------------------------------------------------

REPORT_SIZE = 64

VID_HP = 0x03F0
VID_KINGSTON = 0x0951
PIDS_WIRELESS = (0x068E, 0x16E1)
PIDS_WIRED = (0x088E, 0x16E2)

CMD_GET_CONNECTIVITY = 0x46
CMD_GET_HW_INFO = 0x50
CMD_GET_HEARTBEAT = 0x51
CMD_GET_LED = 0x52
CMD_GET_DPI = 0x53
CMD_GET_BUTTONS = 0x54
CMD_SET_POLLING = 0xD0
CMD_SET_LOW_POWER = 0xD1
CMD_SET_LED = 0xD2
CMD_SET_DPI = 0xD3
CMD_SET_BUTTON = 0xD4
CMD_SET_MACRO_ASSIGN = 0xD5
CMD_SET_MACRO_DATA = 0xD6
CMD_SAVE = 0xDE

# LED zone selectors, as sent in byte 1 of the 0xD2 packet.
LED_LOGO = 0x00
LED_SCROLL = 0x10
LED_BOTH = 0x20
ZONES = {"logo": LED_LOGO, "wheel": LED_SCROLL, "both": LED_BOTH}
EFFECTS = {
    "static": 0x00,
    "spectrum-alt": 0x10,
    "spectrum": 0x12,
    "breathing": 0x20,
    "reactive": 0x30,
}
DPI_SELECT = 0x00
DPI_ENABLE = 0x01
DPI_VALUE = 0x02
DPI_COLOR = 0x03

BTN_TYPES = {"mouse": 0x01, "keyboard": 0x02, "media": 0x03, "macro": 0x04, "dpi": 0x07}

BUTTON_NAMES = ["left", "right", "middle", "forward", "back", "dpi"]

MOUSE_CODES = {
    "left": 0x01, "right": 0x02, "middle": 0x03, "forward": 0x04, "back": 0x05,
}
MEDIA_CODES = {
    "play": 0x00, "playpause": 0x00, "stop": 0x01, "prev": 0x02,
    "previous": 0x02, "next": 0x03, "mute": 0x04,
    "voldown": 0x05, "volume-down": 0x05, "volup": 0x06, "volume-up": 0x06,
}
DPI_CODES = {"toggle": 0x08, "cycle-up": 0x01, "cycle-down": 0x02, "cycle": 0x03}

POLLING = {125: 0x00, 250: 0x01, 500: 0x02, 1000: 0x03}
SPEED_MIN, SPEED_MAX = 0x64, 0x00   # protocol is inverted: 0 = fastest


class DartError(RuntimeError):
    pass


class LinkDown(DartError):
    pass


# --------------------------------------------------------------------------
# device access
# --------------------------------------------------------------------------


def find_device_path() -> str:
    """Locate the vendor (usage page 0xFF00) control interface of the mouse."""
    best: Optional[str] = None
    for entry in sorted(os.listdir("/sys/class/hidraw")):
        uevent = f"/sys/class/hidraw/{entry}/device/uevent"
        try:
            with open(uevent) as fh:
                text = fh.read()
        except OSError:
            continue
        if "HyperX Pulsefire Dart" not in text:
            continue
        hid_id = next(
            (ln.split("=", 1)[1] for ln in text.splitlines() if ln.startswith("HID_ID=")),
            "",
        )
        try:
            _, vid_s, pid_s = hid_id.split(":")
            vid, pid = int(vid_s, 16), int(pid_s, 16)
        except ValueError:
            continue
        if vid not in (VID_HP, VID_KINGSTON):
            continue
        if pid not in PIDS_WIRELESS + PIDS_WIRED:
            continue
        # the control collection is the one whose descriptor starts 06 00 ff
        desc = f"/sys/class/hidraw/{entry}/device/report_descriptor"
        try:
            with open(desc, "rb") as fh:
                if fh.read(3) == b"\x06\x00\xff":
                    return f"/dev/{entry}"
        except OSError:
            pass
        best = best or f"/dev/{entry}"
    if best is None:
        raise DartError(
            "HyperX Pulsefire Dart not found. Is the dongle plugged in?"
        )
    return best


@dataclass
class HardwareInfo:
    product_id: int
    vendor_id: int
    firmware: str
    name: str


@dataclass
class Battery:
    percent: int
    charging: bool


@dataclass
class LedZone:
    effect: int
    speed: int
    brightness: int
    rgb: tuple[int, int, int]
    rgb2: tuple[int, int, int]


@dataclass
class DpiState:
    active: int
    enabled_mask: int
    values: list[Optional[int]]
    raw: bytes


class Dart:
    def __init__(self, path: Optional[str] = None, timeout: float = 1.0):
        self._path = path
        self._fd: Optional[int] = None
        self.timeout = timeout

    # -- lifecycle
    def __enter__(self) -> "Dart":
        self.open()
        return self

    def __exit__(self, *exc) -> bool:
        self.close()
        return False

    @property
    def path(self) -> str:
        if self._path is None:
            self._path = find_device_path()
        return self._path

    def open(self) -> None:
        if self._fd is None:
            self._fd = os.open(self.path, os.O_RDWR | os.O_NONBLOCK)

    def close(self) -> None:
        if self._fd is not None:
            os.close(self._fd)
            self._fd = None

    # -- low level
    def _read_available(self, timeout: float) -> list[bytes]:
        assert self._fd is not None
        out = []
        end = time.time() + timeout
        while True:
            remain = end - time.time()
            if remain <= 0:
                return out
            ready, _, _ = select.select([self._fd], [], [], remain)
            if not ready:
                return out
            try:
                data = os.read(self._fd, 4096)
            except (BlockingIOError, OSError):
                return out
            if data:
                out.append(data)

    def _write(self, payload: Sequence[int]) -> None:
        assert self._fd is not None
        body = bytes(payload)[:REPORT_SIZE].ljust(REPORT_SIZE, b"\x00")
        os.write(self._fd, body)

    def transfer(self, payload: Sequence[int], expect: int,
                 timeout: Optional[float] = None) -> Optional[bytes]:
        self.open()
        self._read_available(0.01)
        self._write(payload)
        deadline = time.time() + (timeout if timeout is not None else self.timeout)
        while True:
            remain = deadline - time.time()
            if remain <= 0:
                return None
            ready, _, _ = select.select([self._fd], [], [], remain)
            if not ready:
                return None
            try:
                data = os.read(self._fd, 4096)
            except (BlockingIOError, OSError):
                return None
            if data and data[0] == expect:
                return data

    @staticmethod
    def _link_up(rep: bytes) -> bool:
        # the dongle answers "<cmd> 00 02 ec .." while the mouse is asleep
        return rep[0x02:0x04] != b"\x02\xec"

    def query(self, cmd: int) -> bytes:
        for _ in range(3):
            rep = self.transfer([cmd], cmd)
            if rep is None:
                time.sleep(0.05)
                continue
            if not self._link_up(rep):
                # Sending a command usually wakes the mouse, and the dongle
                # then answers the *next* query normally.
                time.sleep(0.15)
                retry = self.transfer([cmd], cmd)
                if retry is not None and self._link_up(retry):
                    return retry
                raise LinkDown(
                    "the mouse is asleep (or off). Move the mouse and try again."
                )
            return rep
        raise DartError(f"no reply to command 0x{cmd:02x}")

    # -- state
    def connectivity(self) -> tuple[int, bool]:
        rep = self.transfer([CMD_GET_CONNECTIVITY], CMD_GET_CONNECTIVITY)
        if rep is None:
            raise DartError("no reply to connectivity query")
        return rep[3], rep[4] == 0x01

    def is_present(self) -> bool:
        try:
            return self.connectivity()[1]
        except DartError:
            return False

    def wait_ready(self, timeout: float = 5.0) -> bool:
        end = time.time() + timeout
        while time.time() < end:
            if self.is_present():
                return True
            time.sleep(0.25)
        return False

    def hw_info(self) -> HardwareInfo:
        r = self.query(CMD_GET_HW_INFO)
        return HardwareInfo(
            product_id=r[4] | (r[5] << 8),
            vendor_id=r[6] | (r[7] << 8),
            firmware=f"{r[0x0B]}.{r[0x0A]}.{r[0x09]}.{r[0x08]}",
            name=bytes(r[0x0C:0x21]).split(b"\x00")[0].decode("ascii", "replace"),
        )

    def battery(self) -> Battery:
        r = self.query(CMD_GET_HEARTBEAT)
        return Battery(percent=r[4], charging=r[5] == 0x01)

    def led_state(self) -> dict[str, LedZone]:
        r = self.query(CMD_GET_LED)

        def zone(base: int) -> LedZone:
            # 10-byte block: effect class, effect variant, speed, brightness,
            # primary RGB, secondary RGB. The byte pair encodes the same value
            # that is sent as a single (class << 4 | variant) byte.
            cls, variant = r[base + 0], r[base + 1]
            return LedZone(
                effect=(cls << 4) | variant,
                speed=r[base + 2],
                brightness=r[base + 3],
                rgb=(r[base + 4], r[base + 5], r[base + 6]),
                rgb2=(r[base + 7], r[base + 8], r[base + 9]),
            )

        return {"logo": zone(0x04), "wheel": zone(0x0E)}

    def dpi_state(self) -> DpiState:
        r = self.query(CMD_GET_DPI)
        mask = r[0x05]
        values: list[Optional[int]] = []
        # Measured behaviour: profile slot n is stored at 0x0C + 2n and the
        # enable bitmask uses *direct* bit order (bit 0 = profile 1), unlike the
        # reversed order claimed by the older public notes. A disabled profile
        # reads back as 0, so None is reported for clarity.
        for slot in range(5):
            if not (mask >> slot) & 1:
                values.append(None)
                continue
            off = 0x0C + slot * 2
            values.append((r[off] | (r[off + 1] << 8)) * 50)
        return DpiState(active=r[0x04], enabled_mask=mask, values=values, raw=r)

    def buttons_state(self) -> list[tuple[int, int, int]]:
        r = self.query(CMD_GET_BUTTONS)
        return [(r[0x04 + i * 3], r[0x05 + i * 3], r[0x06 + i * 3]) for i in range(6)]

    # -- writes
    def set_led_zone(
        self,
        zone: int,
        effect: int = 0x00,
        rgb: tuple[int, int, int] = (255, 255, 255),
        brightness: int = 100,
        speed: int = 0,
        rgb2: Optional[tuple[int, int, int]] = None,
    ) -> None:
        """Write one LED zone. ``zone`` must be LED_LOGO or LED_SCROLL."""
        if zone not in (LED_LOGO, LED_SCROLL):
            raise DartError(
                f"zone 0x{zone:02x} is not accepted by the firmware; "
                "use LED_LOGO (0x00) or LED_SCROLL (0x10)"
            )
        second = rgb2 if rgb2 is not None else rgb
        self._write([
            CMD_SET_LED, zone, effect, 0x08,
            rgb[0] & 0xFF, rgb[1] & 0xFF, rgb[2] & 0xFF,
            second[0] & 0xFF, second[1] & 0xFF, second[2] & 0xFF,
            max(0, min(100, brightness)),
            max(0, min(100, speed)),
        ])

    def set_led(
        self,
        zone: int = LED_BOTH,
        effect: int = 0x00,
        rgb: tuple[int, int, int] = (255, 255, 255),
        brightness: int = 100,
        speed: int = 0,
        rgb2: Optional[tuple[int, int, int]] = None,
    ) -> None:
        """Write one or both LED zones.

        The firmware ignores the "both" selector (0x20) on this model, so
        LED_BOTH is expanded into two single-zone writes. Single zones are
        verified to work.
        """
        zones = (LED_LOGO, LED_SCROLL) if zone == LED_BOTH else (zone,)
        for target in zones:
            self.set_led_zone(
                target, effect=effect, rgb=rgb, brightness=brightness,
                speed=speed, rgb2=rgb2,
            )

    def set_dpi_value(self, profile: int, dpi: int) -> None:
        scaled = max(50, min(16000, (dpi // 50) * 50)) // 50
        self._write([CMD_SET_DPI, DPI_VALUE, profile, 0x02,
                     scaled & 0xFF, (scaled >> 8) & 0xFF])

    def set_dpi_enabled(self, mask: int) -> None:
        self._write([CMD_SET_DPI, DPI_ENABLE, 0x00, 0x01, mask & 0x1F])

    def set_dpi_active(self, profile: int) -> None:
        self._write([CMD_SET_DPI, DPI_SELECT, 0x00, 0x01, profile & 0x1F])

    def set_dpi_color(self, profile: int, rgb: tuple[int, int, int]) -> None:
        self._write([CMD_SET_DPI, DPI_COLOR, profile & 0x1F, 0x03,
                     rgb[0] & 0xFF, rgb[1] & 0xFF, rgb[2] & 0xFF])

    def set_polling(self, hz: int) -> None:
        if hz not in POLLING:
            raise DartError(f"polling rate must be one of {sorted(POLLING)}")
        self._write([CMD_SET_POLLING, 0x00, 0x00, 0x01, POLLING[hz]])

    def set_low_power_warning(self, percent: int) -> None:
        self._write([CMD_SET_LOW_POWER, 0x00, 0x00, 0x01,
                     max(0, min(100, percent))])

    def set_button(self, button: int, kind: int, code: int) -> None:
        extra = 0x00 if kind == BTN_TYPES["macro"] else 0x04
        self._write([CMD_SET_BUTTON, button, kind, 0x02, code & 0xFF, extra])

    def save(self) -> None:
        self._write([CMD_SAVE, 0xFF])
        time.sleep(0.2)




# --------------------------------------------------------------------------
# formatting / conversion helpers
# --------------------------------------------------------------------------

SPEED_MIN = 0x64


def parse_color(text: str) -> tuple[int, int, int]:
    """Parse a 6-digit hex colour, with or without a leading '#'."""
    t = text.strip().lstrip("#")
    if len(t) != 6:
        raise ValueError("colour must be 6 hex digits, e.g. ff8800")
    try:
        return int(t[0:2], 16), int(t[2:4], 16), int(t[4:6], 16)
    except ValueError:
        raise ValueError("colour must be 6 hex digits, e.g. ff8800")


def effect_name(value: int) -> str:
    for name, code in EFFECTS.items():
        if code == value:
            return name
    return f"0x{value:02x}"


def ui_speed(protocol_value: int) -> int:
    """Protocol speed is inverted: 0x00 = fastest, 0x64 = slowest."""
    return int(round((SPEED_MIN - protocol_value) * 100 / SPEED_MIN))


def protocol_speed(ui: int) -> int:
    return int(round(SPEED_MIN - (max(0, min(100, ui)) * SPEED_MIN / 100)))


def fmt_rgb(rgb: tuple[int, int, int]) -> str:
    return "#%02x%02x%02x" % rgb


def hexdump(data: bytes, width: int = 16) -> str:
    lines = []
    for i in range(0, len(data), width):
        chunk = data[i:i + width]
        asc = "".join(chr(b) if 32 <= b < 127 else "." for b in chunk)
        lines.append(f"{i:02x}: {chunk.hex(' '):<{width * 3}} {asc}")
    return "\n".join(lines)
