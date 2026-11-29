#!/usr/bin/env python3
"""Macro encoding/decoding for the Pulsefire Dart (commands 0xD5 / 0xD6).

The macro layout comes from the public NGENUITY reverse-engineering notes. It has
NOT been exercised against the target hardware yet, so it is marked experimental
in the CLI. The packet geometry below is what those notes describe:

  0xD6  macro data     up to 6 events per packet, 10 bytes each
  0xD5  macro assign   must follow the last 0xD6 packet

Each 10-byte event row starts with a type marker:
  0x1A keyboard   modifier byte, up to 5 key codes, unknown, delay LE
  0x25 mouse      button code, 0x00, delay LE

Delays are stored in 2 ms units: stored = milliseconds / 2.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Iterable, Sequence

PACKET_SIZE = 64
CMD_MACRO_ASSIGN = 0xD5
CMD_MACRO_DATA = 0xD6

EVENT_KEYBOARD = 0x1A
EVENT_MOUSE = 0x25

MAX_EVENTS_PER_PACKET = 6
CONTINUATION = 0x86

REPEAT_SINGLE = 0x00
REPEAT_TOGGLE = 0x02
REPEAT_HOLD = 0x03

MODIFIERS = {
    "lctrl": 0x01, "lshift": 0x02, "lalt": 0x04, "lwin": 0x08,
    "rctrl": 0x10, "rshift": 0x20, "ralt": 0x40, "rwin": 0x80,
}

MOUSE_BUTTONS = {
    "left": 0x01, "right": 0x02, "middle": 0x03, "forward": 0x04, "back": 0x05,
}


class MacroError(ValueError):
    pass


@dataclass
class KeyEvent:
    """Press and release of a key with modifiers."""
    key: int
    modifiers: int = 0
    hold_ms: int = 0


@dataclass
class MouseEvent:
    """Press and release of a mouse button."""
    button: int
    hold_ms: int = 0


@dataclass
class Delay:
    ms: int


def _delay_units(ms: int) -> int:
    if ms < 0:
        raise MacroError("delay cannot be negative")
    units = int(round(ms / 2))
    if units > 0xFFFF:
        raise MacroError("delay exceeds the protocol maximum of 131070 ms")
    return units


def encode_keyboard(key: int, modifiers: int = 0, delay_units: int = 0) -> bytes:
    if not 0 <= key <= 0xFF:
        raise MacroError("key code must fit in one byte")
    row = bytearray(10)
    row[0] = EVENT_KEYBOARD
    row[1] = modifiers & 0xFF
    row[2] = key
    row[7] = 0x00
    row[8] = delay_units & 0xFF          # low byte first
    row[9] = (delay_units >> 8) & 0xFF
    return bytes(row)


def encode_mouse(button: int, delay_units: int = 0) -> bytes:
    if not 0 <= button <= 0xFF:
        raise MacroError("mouse button must fit in one byte")
    row = bytearray(10)
    row[0] = EVENT_MOUSE
    row[1] = button
    row[2] = 0x00
    row[8] = delay_units & 0xFF
    row[9] = (delay_units >> 8) & 0xFF
    return bytes(row)


def encode_delay(ms: int) -> bytes:
    row = bytearray(10)
    units = _delay_units(ms)
    row[0] = units & 0xFF
    row[1] = (units >> 8) & 0xFF
    return bytes(row)


def build_macro_packets(button: int, events: Sequence[Iterable],
                        repeat: int = REPEAT_SINGLE) -> list[bytes]:
    """Return the full 0xD6...0xD5 packet sequence for one button.

    ``events`` may contain KeyEvent, MouseEvent and Delay instances.
    """
    rows: list[bytes] = []
    pending_delay = 0

    for event in events:
        if isinstance(event, Delay):
            pending_delay += event.ms
            continue

        if pending_delay:
            rows.append(encode_delay(pending_delay))
            pending_delay = 0

        if isinstance(event, KeyEvent):
            units = _delay_units(event.hold_ms)
            rows.append(encode_keyboard(event.key, event.modifiers, units))
        elif isinstance(event, MouseEvent):
            units = _delay_units(event.hold_ms)
            rows.append(encode_mouse(event.button, units))
        else:
            raise MacroError(f"unsupported event type: {type(event).__name__}")

    if pending_delay:
        rows.append(encode_delay(pending_delay))

    if not rows:
        raise MacroError("a macro needs at least one event")
    if len(rows) > 0xFE:
        raise MacroError("macro has too many events")

    packets: list[bytes] = []
    chunks = [rows[i:i + MAX_EVENTS_PER_PACKET]
              for i in range(0, len(rows), MAX_EVENTS_PER_PACKET)]

    for index, chunk in enumerate(chunks):
        is_last = index == len(chunks) - 1
        payload = bytearray(PACKET_SIZE)
        payload[0] = CMD_MACRO_DATA
        payload[1] = button
        payload[2] = index
        # The notes record 0x86 as the "more packets follow" marker and the
        # event count on the final packet.
        payload[3] = len(chunk) if is_last else CONTINUATION
        for slot, row in enumerate(chunk):
            payload[4 + slot * 10: 4 + slot * 10 + 10] = row
        packets.append(bytes(payload))

    assign = bytearray(PACKET_SIZE)
    assign[0] = CMD_MACRO_ASSIGN
    assign[1] = button
    assign[2] = 0x00
    assign[3] = 0x05
    assign[4] = len(rows) & 0xFF
    assign[5] = 0x00
    assign[6] = repeat
    packets.append(bytes(assign))
    return packets


def parse_macro_header(packet: bytes) -> dict:
    """Decode a 0xD5 macro-assignment packet."""
    if packet[0] != CMD_MACRO_ASSIGN:
        raise MacroError("not a macro assignment packet")
    return {
        "button": packet[1],
        "event_count": packet[4],
        "repeat": packet[6],
    }


def parse_macro_data(packet: bytes) -> list[dict]:
    """Decode the event rows of one 0xD6 packet."""
    if packet[0] != CMD_MACRO_DATA:
        raise MacroError("not a macro data packet")
    count = packet[3]
    if count == CONTINUATION:
        count = MAX_EVENTS_PER_PACKET
    events = []
    for slot in range(min(count, MAX_EVENTS_PER_PACKET)):
        row = packet[4 + slot * 10: 14 + slot * 10]
        if not any(row):
            continue
        kind = row[0]
        delay = row[8] | (row[9] << 8)
        if kind == EVENT_KEYBOARD:
            events.append({"type": "key", "modifiers": row[1],
                           "key": row[2], "delay_ms": delay * 2})
        elif kind == EVENT_MOUSE:
            events.append({"type": "mouse", "button": row[1],
                           "delay_ms": delay * 2})
        else:
            events.append({"type": "delay", "delay_ms": (row[0] | (row[1] << 8)) * 2})
    return events
