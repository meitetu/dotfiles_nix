# Sweet IME (fcitx5 アドオン) 導入手順

このホスト (`akari`) に Sweet IME を入れるための手順と、実施済みの内容。
上流: https://github.com/frost-1256/sweet-ime

## 1. dotfiles 側の変更 (実施済み)

### flake.nix

```nix
inputs = {
  # ...
  # nixpkgs を follows しないこと。sweet-ime は自分の flake に固定した
  # nixpkgs でビルドしたものを https://sweet-ime.cachix.org に置いている。
  sweet-ime.url = "github:frost-1256/sweet-ime";
};

nixConfig = {
  extra-substituters = [
    "https://cache.lantian.pub/lantian"
    "https://sonora.cachix.org"
    "https://sweet-ime.cachix.org"
  ];
  extra-trusted-public-keys = [
    "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
    "sonora.cachix.org-1:qbPeDsvZPbwUWHpQS5Oe0bjz5oHAVscHem+MCzwrc9Q="
    "sweet-ime.cachix.org-1:KrnImhtgcdSD1qlYusdBprFJWl/AsgL24H+QUwDZbIY="
  ];
};
```

### hosts/akari/default.nix

`nix.settings` に substituter と公開鍵を追加 (ビルドをキャッシュから取るため)。

### modules/akari/default.nix

`i18n.inputMethod.fcitx5.addons` にアドオンを追加し、
入力メソッド一覧 (`profile`) に `sweetime` を追加。

```nix
fcitx5.addons = with pkgs; [
  fcitx5-mozc
  inputs.sweet-ime.packages.${pkgs.stdenv.hostPlatform.system}.default
  fcitx5-gtk
  qt6Packages.fcitx5-configtool
  qt6Packages.fcitx5-qt
];
```

```nix
fcitx5.settings.inputMethod = {
  # ...
  "Groups/0/Items/2" = {
    Name = "sweetime";
    Layout = "";
  };
};
```

## 2. 反映

```sh
cd ~/dotfiles_nix
nix flake lock            # sweet-ime の input をロック
nix build .#nixosConfigurations.akari.config.system.build.toplevel --accept-flake-config
sudo nixos-rebuild switch --flake .#akari
```

## 3. 使う

- `Super+Space` (または設定した TriggerKeys) で入力メソッドを切り替え、
  一覧から **Sweet IME** を選ぶ。
- 設定アプリ: `sweet-settings` (アプリ一覧の「Sweet IME の設定」)。
- 設定ファイル: `~/.config/sweet-ime/config.txt`
- 学習・ユーザー辞書: `~/.config/sweet-ime/{history.tsv,user_dict.tsv}`
- fcitx5 のテーマ: **設定 → テーマ** から選ぶと
  `~/.local/share/fcitx5/themes/sweet-ime*` に書き出される。
  Home Manager で `classicui.conf` を管理しているので、使う場合は
  そちらで `Theme = sweet-ime` を設定する (現在は `Theme=akari-star`)。

## 4. AI 変換 (zenz モデル, 任意)

実施済み。モデルは `~/.local/share/sweet-ime/zenz.swz` (xsmall, 約 98 MiB)。

```sh
# パッケージ同梱のスクリプトを使う (fcitx5 を再起動すると読み込まれる)
$(nix build --print-out-paths github:frost-1256/sweet-ime)/share/sweet-ime/get-zenz.sh
```

より正確な small モデル (~380 MB) にする場合:

```sh
$(nix build --print-out-paths github:frost-1256/sweet-ime)/share/sweet-ime/get-zenz.sh Miwa-Keita/zenz-v3.1-small
```

## メモ

- `~/.config/fcitx5/profile` があると `/etc/xdg/fcitx5/profile` より優先される。
  NixOS モジュールの設定を効かせるため、退避した
  (`profile.bak.*`, `profile.user-*` が残っている)。
- fcitx5 は、その時点で存在しない入力メソッドを起動時に `profile` から
  削除する。NixOS の設定を反映する前にユーザー側 `profile` を置くと
  `sweetime` の行が消えるので注意。
