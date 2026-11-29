#!/usr/bin/env python3
"""i18n strings for dartgui.

Two independent axes:

* **language** - ``en`` or ``ja``.
* **tone** - ``plain`` or ``pompom``. ``pompom`` is a cheerful, casual voice
  aimed at users who want the app to feel friendly rather than technical.

Use ``--lang ja --tone pompom`` (or the selectors in the window) to combine
them. Strings are looked up with ``t("key")``; unknown keys fall back to the
plain English text so a missing translation never breaks the UI.
"""

from __future__ import annotations

import json
import os
from typing import Optional

TRANSLATIONS: dict[str, dict[str, dict[str, str]]] = {
    # ------------------------------------------------------------------
    "en": {
        "plain": {
            "title": "Pulsefire Dart",
            "refresh": "Refresh",
            "tab_status": "Status",
            "tab_lighting": "Lighting",
            "tab_dpi": "DPI",
            "tab_buttons": "Buttons",
            "section_device": "Device",
            "name": "Name",
            "usb": "USB ID",
            "firmware": "Firmware",
            "battery": "Battery",
            "device": "Device",
            "section_battery": "Battery",
            "section_save": "Save",
            "save_button": "Write to on-board memory",
            "save_hint": "Without this, changes are lost when the mouse sleeps.",
            "logo": "Logo",
            "wheel": "Scroll wheel",
            "effect": "Effect",
            "colour": "Colour",
            "custom": "Custom",
            "brightness": "Brightness",
            "effect_speed": "Effect speed",
            "apply_both": "Apply logo settings to both zones",
            "section_dpi": "DPI profiles",
            "profile": "Profile {n}",
            "activate": "Activate",
            "section_polling": "Polling rate",
            "rate": "Rate",
            "apply": "Apply",
            "polling_note": (
                "The device accepts this but never reports the rate back, "
                "so the change cannot be verified."
            ),
            "section_buttons": "Button assignments",
            "buttons_warning": (
                "Changing a button writes it to on-board memory immediately. "
                "Only remap buttons you are willing to change."
            ),
            "unchanged": "unchanged",
            "reading": "reading…",
            "error": "error",
            "wireless": "wireless",
            "wired": "wired",
            "asleep": (
                "The mouse is asleep. Move it or switch it on, then Refresh."
            ),
            "charging": "charging",
            "on_battery": "on battery",
            "saved": "Written to on-board memory",
            "applied_both": "Applied to both zones",
            "profile_active": "Profile {n} is now active",
            "polling_set": "Polling rate set to {hz} Hz",
            "remapped": "{button} remapped",
            "pick_function": "Pick a function first",
            "language": "Language",
            "tone": "Tone",
            "effect_static": "Static",
            "effect_breathing": "Breathing",
            "effect_spectrum": "Spectrum cycle",
            "effect_spectrum_alt": "Spectrum (alt)",
            "effect_reactive": "Reactive",
            "colour_red": "Red",
            "colour_orange": "Orange",
            "colour_yellow": "Yellow",
            "colour_green": "Green",
            "colour_cyan": "Cyan",
            "colour_blue": "Blue",
            "colour_purple": "Purple",
            "colour_white": "White",
            "mouse": "mouse",
            "media": "media",
            "dpi": "dpi",
        },
        "pompom": {
            "title": "Pulsefire Dart setup",
            "name": "name",
            "usb": "USB ID",
            "firmware": "firmware",
            "battery": "battery",
            "device": "device",
            "logo": "logo",
            "wheel": "wheel",
            "refresh": "reload",
            "tab_status": "how it's doing",
            "tab_lighting": "lights",
            "tab_dpi": "DPI",
            "tab_buttons": "buttons",
            "section_device": "about the mouse",
            "section_battery": "battery",
            "section_save": "keep it",
            "save_button": "Save it in the mouse",
            "save_hint": "Skip this and your settings vanish when the mouse naps.",
            "effect": "light style",
            "colour": "colour",
            "custom": "pick your own",
            "brightness": "how bright",
            "effect_speed": "how fast",
            "apply_both": "use the same for both spots",
            "section_dpi": "DPI profiles",
            "profile": "Profile {n}",
            "activate": "use this one",
            "section_polling": "Polling rate",
            "rate": "rate",
            "apply": "do it",
            "polling_note": (
                "The mouse takes this but won't tell us the current value back, "
                "so we can't check whether it really changed."
            ),
            "section_buttons": "button jobs",
            "buttons_warning": (
                "Changing a button is remembered by the mouse right away. "
                "Only touch buttons you're happy to change."
            ),
            "unchanged": "leave it alone",
            "reading": "looking...",
            "error": "oops",
            "wireless": "wireless",
            "wired": "wired",
            "asleep": (
                "The mouse is asleep. Give it a wiggle or flip the switch, "
                "then hit reload."
            ),
            "charging": "charging",
            "on_battery": "running on battery",
            "saved": "Done! The mouse remembers it now.",
            "applied_both": "Both spots are set up the same.",
            "profile_active": "Switched to profile {n}.",
            "polling_set": "Polling rate is {hz} Hz now.",
            "remapped": "{button} got a new job.",
            "pick_function": "Pick a job first!",
            "language": "language",
            "tone": "voice",
            "effect_static": "one colour",
            "effect_breathing": "breathing",
            "effect_spectrum": "rainbow",
            "effect_spectrum_alt": "rainbow (other)",
            "effect_reactive": "lights up when pressed",
            "colour_red": "red",
            "colour_orange": "orange",
            "colour_yellow": "yellow",
            "colour_green": "green",
            "colour_cyan": "cyan",
            "colour_blue": "blue",
            "colour_purple": "purple",
            "colour_white": "white",
            "mouse": "mouse",
            "media": "media",
            "dpi": "DPI",
        },
    },
    # ------------------------------------------------------------------
    "ja": {
        "plain": {
            "title": "Pulsefire Dart 設定",
            "refresh": "再読み込み",
            "tab_status": "状態",
            "tab_lighting": "ライティング",
            "tab_dpi": "DPI",
            "tab_buttons": "ボタン",
            "section_device": "デバイス",
            "name": "名前",
            "usb": "USB ID",
            "firmware": "ファームウェア",
            "battery": "バッテリー",
            "device": "デバイス",
            "section_battery": "バッテリー",
            "section_save": "保存",
            "save_button": "マウスに書き込む",
            "save_hint": "これを実行しないと、マウスがスリープしたときに設定が失われます。",
            "logo": "ロゴ",
            "wheel": "スクロールホイール",
            "effect": "エフェクト",
            "colour": "色",
            "custom": "カスタム",
            "brightness": "明るさ",
            "effect_speed": "エフェクト速度",
            "apply_both": "ロゴの設定を両方のゾーンに適用",
            "section_dpi": "DPI プロファイル",
            "profile": "プロファイル {n}",
            "activate": "有効にする",
            "section_polling": "ポーリングレート",
            "rate": "レート",
            "apply": "適用",
            "polling_note": (
                "デバイスはこの設定を受け付けますが、現在値は返しません。"
                "そのため変更を検証できません。"
            ),
            "section_buttons": "ボタンの割り当て",
            "buttons_warning": (
                "ボタンを変更すると即座にオンボードメモリへ書き込まれます。"
                "変更してよいボタンだけ操作してください。"
            ),
            "unchanged": "変更しない",
            "reading": "読み込み中…",
            "error": "エラー",
            "wireless": "無線",
            "wired": "有線",
            "asleep": "マウスがスリープしています。動かすか電源を入れてから再読み込みしてください。",
            "charging": "充電中",
            "on_battery": "バッテリー駆動",
            "saved": "オンボードメモリに書き込みました",
            "applied_both": "両方のゾーンに適用しました",
            "profile_active": "プロファイル {n} を有効にしました",
            "polling_set": "ポーリングレートを {hz} Hz に設定しました",
            "remapped": "{button} の割り当てを変更しました",
            "pick_function": "先に機能を選んでください",
            "language": "言語",
            "tone": "文体",
            "effect_static": "固定色",
            "effect_breathing": "呼吸",
            "effect_spectrum": "スペクトル巡回",
            "effect_spectrum_alt": "スペクトル(別)",
            "effect_reactive": "リアクティブ",
            "colour_red": "赤",
            "colour_orange": "オレンジ",
            "colour_yellow": "黄",
            "colour_green": "緑",
            "colour_cyan": "水色",
            "colour_blue": "青",
            "colour_purple": "紫",
            "colour_white": "白",
            "mouse": "マウス",
            "media": "メディア",
            "dpi": "DPI",
        },
        "pompom": {
            "title": "Pulsefire Dart の せってい",
            "name": "なまえ",
            "usb": "USB ID",
            "firmware": "ファームウェア",
            "battery": "でんち",
            "device": "デバイス",
            "refresh": "よみなおす",
            "tab_status": "じょうたい",
            "tab_lighting": "ひかり",
            "tab_dpi": "DPI",
            "tab_buttons": "ボタン",
            "section_device": "マウスの こと",
            "section_battery": "でんち",
            "section_save": "ほぞん",
            "save_button": "マウスに おぼえさせる",
            "save_hint": "これを おさないと、マウスが ねたときに きえちゃうよ。",
            "logo": "ロゴ",
            "wheel": "ホイール",
            "effect": "ひかりかた",
            "colour": "いろ",
            "custom": "すきな いろ",
            "brightness": "あかるさ",
            "effect_speed": "はやさ",
            "apply_both": "りょうほうに おなじ せっていを つかう",
            "section_dpi": "DPI の せってい",
            "profile": "プロファイル {n}",
            "activate": "これに する",
            "section_polling": "ポーリングレート",
            "rate": "はやさ",
            "apply": "これに する",
            "polling_note": (
                "マウスは これ を うけとるけど、いま の あたい は "
                "おしえて くれない んだ。だから ほんとうに "
                "かわった か は わからない よ。"
            ),
            "section_buttons": "ボタン の わりあて",
            "buttons_warning": (
                "ボタン を かえる と すぐ に マウス に おぼえ られ ちゃう よ。"
                " かえ て も いい ボタン だけ さわって ね。"
            ),
            "unchanged": "かえない",
            "reading": "よみこみ ちゅう…",
            "error": "こまったな",
            "wireless": "むせん",
            "wired": "ゆせん",
            "asleep": (
                "マウス が ねてる みたい。ちょっと うごかす か、"
                "スイッチ を いれて から 「よみなおす」 を おして ね。"
            ),
            "charging": "じゅうでん ちゅう",
            "on_battery": "でんち で うごいて る",
            "saved": "やった! マウス に おぼえ させた よ",
            "applied_both": "りょうほう に せってい した よ",
            "profile_active": "プロファイル {n} に きりかえた よ",
            "polling_set": "ポーリングレート を {hz} Hz に した よ",
            "remapped": "{button} の わりあて を かえた よ",
            "pick_function": "さき に きのう を えらんで ね",
            "language": "ことば",
            "tone": "はなしかた",
            "effect_static": "そのまま",
            "effect_breathing": "いき してる かんじ",
            "effect_spectrum": "にじいろ",
            "effect_spectrum_alt": "にじいろ (べつ)",
            "effect_reactive": "おしたら ひかる",
            "colour_red": "あか",
            "colour_orange": "オレンジ",
            "colour_yellow": "きいろ",
            "colour_green": "みどり",
            "colour_cyan": "みずいろ",
            "colour_blue": "あお",
            "colour_purple": "むらさき",
            "colour_white": "しろ",
            "mouse": "マウス",
            "media": "メディア",
            "dpi": "DPI",
        },
    },
}

LANGUAGES = ["en", "ja"]
TONES = ["plain", "pompom"]

SETTINGS_PATH = os.path.expanduser("~/.config/dartgui/settings.json")


class Translator:
    """Resolves UI strings for a (language, tone) pair."""

    def __init__(self, language: str = "en", tone: str = "plain"):
        self.language = language if language in LANGUAGES else "en"
        self.tone = tone if tone in TONES else "plain"
        self._listeners = []

    # -- lookup
    def get(self, key: str, **fmt) -> str:
        # 1. requested language + tone
        text = TRANSLATIONS.get(self.language, {}).get(self.tone, {}).get(key)
        # 2. requested language, plain tone
        if text is None:
            text = TRANSLATIONS.get(self.language, {}).get("plain", {}).get(key)
        # 3. English plain as the last resort
        if text is None:
            text = TRANSLATIONS["en"]["plain"].get(key, key)
        return text.format(**fmt) if fmt else text

    __call__ = get

    # -- mutation
    def set_language(self, language: str) -> None:
        if language in LANGUAGES and language != self.language:
            self.language = language
            self._notify()

    def set_tone(self, tone: str) -> None:
        if tone in TONES and tone != self.tone:
            self.tone = tone
            self._notify()

    # -- reactive rebuild
    def on_change(self, callback) -> None:
        self._listeners.append(callback)

    def _notify(self) -> None:
        for callback in self._listeners:
            callback()

    # -- persistence
    def load(self) -> None:
        try:
            with open(SETTINGS_PATH) as fh:
                data = json.load(fh)
        except (OSError, ValueError):
            return
        if data.get("language") in LANGUAGES:
            self.language = data["language"]
        if data.get("tone") in TONES:
            self.tone = data["tone"]

    def save(self) -> None:
        try:
            os.makedirs(os.path.dirname(SETTINGS_PATH), exist_ok=True)
            with open(SETTINGS_PATH, "w") as fh:
                json.dump({"language": self.language, "tone": self.tone}, fh,
                          indent=2)
        except OSError:
            pass


if __name__ == "__main__":
    # Quick check that every key exists in every combination.
    keys = set(TRANSLATIONS["en"]["plain"])
    for lang, tones in TRANSLATIONS.items():
        for tone, table in tones.items():
            missing = keys - set(table)
            if missing:
                print(f"{lang}/{tone} missing plain keys: {sorted(missing)}")
            extra = set(table) - keys
            if extra:
                print(f"{lang}/{tone} has extra keys: {sorted(extra)}")
    print("key sets are consistent")
