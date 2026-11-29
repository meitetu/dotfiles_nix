# AI 引き継ぎメモ

このリポジトリを引き継ぐ AI エージェント向けの文書。
作業を始めるときに最初にこれを読むこと。

最終更新: 2026-11-28

---

## 1. これは何か

`meitetu` の **NixOS + Home Manager** による dotfiles。
元は Arch Linux 上の Hyprland + Quickshell カスタムテーマ「Akari Hoshizaki」で、
それを NixOS へ移行したもの。

| 項目 | 値 |
| :--- | :--- |
| リポジトリ | `~/dotfiles_nix` (作業ディレクトリ) |
| ユーザー | `meitetu` |
| ホスト名 | `akari` |
| テーマ | Akari Hoshizaki — Material 3 ダーク / コーラルピンク `#FF4E7A` + エメラルド |

### このマシンの実体 (必ず実機で再確認すること)

| 項目 | 値 |
| :--- | :--- |
| OS | NixOS 27.05 (Axolotl), `nixos-unstable` ではなく `nixpkgs/master` を追跡 |
| カーネル | `7.3.6-cachyos` (nix-cachyos-kernel) |
| CPU | Intel Core i7-10700 (8C/16T) |
| GPU | AMD Radeon RX 7600 (Navi 33, `radeonsi`) |
| メモリ | 31 GiB |
| `/` | `sda2` 489G btrfs (`/nix`, `/home` も同一) |
| `/mnt/WDDATA` | `sdc1` 931G NTFS — **Download / Picture はここ** |
| `/mnt/Local` | `sdb3` 894G NTFS |
| モニタ | `DP-1` 1920x1080 @ (1366,0) 右 / `DP-2` 1366x768 @ (0,312) 左(下端揃え) |
| オーディオ | PipeWire 1.6.11 + `pipewire-pulse` |
| カメラ | ELECOM 2MP Webcam — `/dev/video2` RGB (MJPG) / `/dev/video4` IR (GREY) |

---

## 2. 構成

```
flake.nix                  エントリポイント
hosts/akari/
  default.nix              NixOS システム設定 (「configuration.nix」に相当)
  home.nix                 ユーザー設定 / 有効化するモジュール / mimeapps
  hardware-configuration.nix  (gitignore 対象・各自生成)
modules/
  akari/
    default.nix            NixOS モジュール (programs.akari.*, services.gaze, pkgs overlay)
    home.nix               Home Manager モジュール (programs.akari.*)
    bin/                   akari-ctl / akari-wallpaper / akari-dpms / akari-sshd-* など
    config/
      hypr/                hyprland.lua + modules/*.lua, hyprlock.conf, hypridle.conf
      quickshell/akari/    shell.qml, bar/, panel/, overlays/, dashboard/, services/
      kitty/ wofi/ cava/ btop/ fastfetch/ fcitx5/ fontconfig/
  zsh/                     .zshrc, plugins.toml (sheldon)
  nvim/                    lazy.nvim + catppuccin + mason
  starship/                starship.toml
pkgs/                       nixpkgs に無いものを自前で包む (下記)
```

### `pkgs/` の中身 — nixpkgs に無い / flake が無いもの

| ディレクトリ | 中身 | 入手方法 |
| :--- | :--- | :--- |
| `orca-ide/` | Orca IDE (orca.dev) エージェント型 IDE | 公式 `.deb` を `dpkg-deb -x` で展開 + `autoPatchelfHook` |
| `command-code/` | Command Code CLI (commandcode.ai) | npm tarball。**devDependencies を落とした `package-lock.json` を同梱** |
| `dartctl/` | HyperX Pulsefire Dart 制御 (dartctl / dartgui) | 自作。**1ファイル `dartctl.py` に CLI+GUI+翻訳**。`build_single.py` で生成、`HANDOFF.md` に経緯 |

`orca-ide` と `command-code` は `modules/akari/default.nix` の `nixpkgs.overlays` で
`prev.callPackage ../../pkgs/<name> { }` として生やして `systemPackages` から使う。

**`dartctl` は `programs.dartctl.enable = true`** で有効化する (hosts/akari/default.nix)。

---

## 3. 重要な設計判断 (理由つき)

### 3.1 `configuration.nix` という名前を使っていない

`hosts/akari/default.nix` がその役割。flake の慣習に合わせている。
「configuration.nix は?」と聞かれたらこれを案内する。

### 3.2 `modules/akari` と `modules/akari/home.nix` の二重構成

- `modules/akari/default.nix` … NixOS モジュール
- `modules/akari/home.nix` … Home Manager モジュール

同じ `programs.akari.*` でもスコープが違う。**flake.nix の両方で import が必要**:

- `nixosConfigurations.akari.modules` に `./modules/akari`
- `home-manager.sharedModules` に **4つとも**
  (`./modules/akari/home.nix`, `./modules/zsh`, `./modules/nvim`, `./modules/starship`)

### 3.3 nixpkgs は `master` を追跡している

```nix
nixpkgs.url = "github:NixOS/nixpkgs/master";
```

27.05 がまだ `nixos-unstable` チャンネルに出ていなかったため。**Home Manager は 26.11 のまま**で
バージョン不一致の警告が出るが、実害は出ていない (評価警告のみ)。

!!! 26.11 に戻すなら `git checkout flake.nix` + 古い `flake.lock` の復元が必要。

### 3.4 顔認証は外部 flake (`GunduLabs/gaze`)

nixpkgs に `gaze` は無い。`howdy` は IR カメラ前提で別物。

```nix
inputs.gaze.url = "github:GunduLabs/gaze";
inputs.gaze.inputs.nixpkgs.follows = "nixpkgs";
```

- `gazed` は ONNX Runtime 1.21+ を要求。古い nixpkgs だと起動時に落ちる。
- PAM: `security.pam.services.hyprlock.gaze = { enable = true; simultaneous = true; }`
- **`services.gaze.mutableConfig = false` が必須**。既定の `true` だと
  `/etc/gaze/config.toml` を初回しか生成せず、`settings` を書いても反映されない。

#### カメラの指定 (2026-11 に実際に踏んだ)

ELECOM 2MP は **RGB と IR が同じ VID:PID (`056e:701e`)** なので `usb:` 指定では区別できない。
`/dev/video*` を直指定する:

```nix
services.gaze.settings.cameras = {
  rgb = "/dev/video2";   # MJPG (カラー)
  ir  = "/dev/video4";   # GREY (赤外線)
};
```

USB を挿し替えると番号が変わる。変更したら `v4l2-ctl --list-devices` で確認し直すこと。

### 3.5 ロック画面は **Quickshell** に統一する

`hypridle` の `on-timeout` に `loginctl lock-session` を書くと **Hyprland が hyprlock を起動**し、
Quickshell の `WlSessionLock` と競合して「別アプリのロック画面」が出る。

正しい設定:

```ini
general {
    lock_cmd = $HOME/.local/bin/akari-ctl lock
    before_sleep_cmd = $HOME/.local/bin/akari-ctl lock
    after_sleep_cmd = $HOME/.local/bin/akari-dpms on
}
listener {
    timeout = 600
    on-timeout = $HOME/.local/bin/akari-ctl lock
    on-resume = $HOME/.local/bin/akari-dpms on
}
```

#### `akari-ctl` は quickshell を自力で探す (2026-11 に実際に踏んだ)

`hypridle.service` (systemd) の PATH は **hyprland / hyprlock / procps / coreutils だけ**で、
Home Manager のプロファイル (`/etc/profiles/per-user/meitetu/bin`) が入っていない。
そのため `qs_call` が `quickshell: command not found` で失敗し、`|| hyprlock` に
フォールバックして自動ロックだけ hyprlock になっていた。

`akari-ctl` の `find_quickshell()` が絶対パスで解決する:

```
$HOME/.nix-profile/bin/quickshell
/etc/profiles/per-user/$(id -un)/bin/quickshell
/run/current-system/sw/bin/quickshell
```

### 3.6 PAM は `hyprlock` サービス名を使う

```nix
security.pam.services.hyprlock.gaze = { enable = true; simultaneous = true; };
```

`/etc/pam.d/hyprlock` 自体が顔認証 + パスワードの simultaneous 構成になる。
`hyprlock-gaze` のような別名の PAM ファイルは**存在しない**。指定すると
`Cannot start PamContext ... is not a file` になる。

### 3.7 Thunar の「展開」は `THUNARX_DIRS` が必要

`thunar-archive-plugin` は別パッケージにあり、Thunar は既定で自分自身の
`lib/thunarx-3` しか見ない。`config/hypr/modules/env.lua` で:

```lua
hl.env("THUNARX_DIRS", "/run/current-system/sw/lib/thunarx-3")
```

### 3.8 カーソルテーマは変換スクリプトで生成する

`nanahira` は Windows の `.ani` 配布物 (二次配布禁止)。リポジトリに含めず、
`~/.local/share/akari/cursor-src` に置いて `~/.local/bin/akari-cursor-install` で変換する。

**Xcursor は名前で引く**ので、別名が無いとその場面だけ Adwaita にフォールバックする。
`akari-cursor-install` は Adwaita が持つ全名前を埋める (58 → 79個)。

### 3.9 壁紙はリポジトリに入れない

著作権のため `.gitignore` で画像を除外。`programs.akari.wallpaper` で各自指定する。
実体は `~/.local/share/wallpapers/akari.jpg`、`AKARI_DEFAULT_WALL` で上書き可。

### 3.10 DPMS off は無効化してある

2026-11-27 に **hypridle の二重起動 → タイマー二重発火 → DPMS-off 中に Hyprland の
メインスレッドがスピンし、両出力が disable されたまま復帰不能** (GDM 再起動が必要だった)。
`autostart.lua` から `hl.exec_cmd("hypridle")` を外し、`hypridle.service` に単一化済み。
DPMS off の listener はコメントアウトしたままにすること。

---

## 4. ハマりどころ (実際に踏んだもの)

### Nix

| 症状 | 対処 |
| :--- | :--- |
| `Path 'flake.nix' is not tracked by Git` | `git add -N <file>` |
| `attribute 'xdg.dataFile' already defined` | `lib.mkMerge` でまとめる |
| `services.networkmanager does not exist` | `networking.networkmanager` |
| `noto-fonts-emoji` が無い | `noto-fonts-color-emoji` |
| `polkit-kde-agent-1` が無い | `kdePackages.polkit-kde-agent-1` |
| `dolphin` が無い | KDE アプリは `kdePackages.*` 配下 |
| `fcitx5-configtool` が無い | `qt6Packages.fcitx5-configtool` |
| `programs.git.extraConfig` が無効 | `programs.git.settings` (新API) |
| `programs.zsh.initExtraFirst` が無効 | `initContent` + `lib.mkBefore` |
| `.config/zsh/.zshrc` が衝突 | Home Manager が `dotDir` に書く。自前配置しない |
| `xorg.libX11` の deprecation 警告 | `libx11`, `libxcb` … の新名称を使う |
| npm パッケージが `ETARGET` | `package.json` の `devDependencies` に npm 未公開版が混ざる。落として lock を同梱 |
| `--package-lock-only` が通らない | `devDependencies`/`scripts` を消してから実行 |

### 実行時

| 症状 | 原因 / 対処 |
| :--- | :--- |
| 自動ロックだけ別アプリ | `hypridle` の PATH に `quickshell` が無い。`akari-ctl` の `find_quickshell` 参照 |
| 顔認証が「unavailable」 | カメラの `/dev/video*` が変わった。`v4l2-ctl --list-devices` |
| `hyprlock.conf` の `general:grace` エラー | v0.9.7 で CLI 引数 `--grace` に移動。設定ファイルからは削除すること |
| Discord の画面共有で音が出ない | 多くは Discord 側の設定。システム側は `vencord-screen-share` が作られていれば正常 |
| `hyprctl keyword` が unknown request | 0.57 では `hyprctl eval 'hl.monitor({...})'` / `hl.dsp.*` を使う |
| `akari-ctl: command not found` | `~/.local/bin` が PATH に無い。`home.sessionPath` で追加済み |
| Quickshell のロック画面で顔認証が「使えない」 | まず `journalctl -u gazed` を見る。`matched=false` は「顔が一致しなかった」だけで仕組みは正常 |

### セッション再読み込みの必要性

`~/.config` 配下の変更は **`nixos-rebuild switch` だけでは反映されない**ことがある:

```bash
# Quickshell (GUI)
akari-ctl shell-stop && akari-ctl shell-start

# hypridle (PATH/設定が固定されるため、設定変更時は再起動が必須)
systemctl --user restart hypridle
```

---

## 5. ユーザーの好み・作業スタイル

- 日本語。キャラクター口調のエージェント設定あり (`~/CLAUDE.md`)
- **技術的な正確さが最優先**。ごまかし・推測を嫌う
- 動かないものを「動いた」と言うと強く指摘される。**必ず実機で検証してから報告**
- スクリーンショットで見た目を確認することを好む
- **破壊的操作の前には必ず確認を取る**
- 「アイコンが文字化け」でも実際は正常なことがある。拡大して確認してから判断
- 一度に複数のタスクを頼むことが多い。抜け漏れを嫌う
- 特権操作 (`nixos-rebuild switch`, `systemctl restart display-manager`) は**ユーザー自身が実行**する。
  エージェントに sudo パスワードは無い
- 外出中など sudo が使えない状況では、`systemd-inhibit` でスリープを止めてビルドを回す運用をした実績あり

### 作業の進め方

1. 設定を書いたら **必ず `nix build` で評価する**
2. 評価が通っても実機で動くとは限らない。可能な限り実機確認
3. 変更前に関連ファイルのバックアップを取る
4. コミットはユーザー名 `meitetu` で行う

---

## 6. 起動時のチェックリスト

```bash
# OS / 世代
nixos-version
readlink /run/current-system

# 常駐プロセス
pgrep -x Hyprland; pgrep -f 'quickshell.*akari'
systemctl --user is-active hypridle
systemctl is-active sshd gazed

# 音声
pactl info | grep -i 'server name'

# 顔認証
gaze list-faces
systemctl status gazed

# モニタ
hyprctl monitors
```

### 定期確認したい項目

- [ ] `flake.lock` の `nixpkgs` が `master` のままで良いか
- [ ] Home Manager が 27.05 に対応したら `nix flake update home-manager`
- [ ] `/etc/gaze/config.toml` のカメラ番号が現状と一致しているか
- [ ] SSH は外向きに開いている (`PasswordAuthentication = true`)。鍵認証へ移行するか要検討
- [ ] DPMS off の listener を復活させるかどうか (要 `akari-dpms on` の retry 検証)

---

## 7. ビルド・適用コマンド

```bash
cd ~/dotfiles_nix

# 評価のみ (速い)
nix flake show
nix eval .#nixosConfigurations.akari.config.system.build.toplevel.drvPath

# 実際にビルド (結構重い)
nix build .#nixosConfigurations.akari.config.system.build.toplevel --no-link --print-out-paths

# 適用 (ユーザーが実行)
sudo nixos-rebuild switch --flake ~/dotfiles_nix#akari

# 戻す
sudo nixos-rebuild switch --rollback

# 外出中など sudo 無しで長時間ビルドするとき
setsid -f systemd-inhibit --what=sleep:idle:handle-lid-switch \
  --who="nix build" --why="rebuild" --mode=block \
  bash -c 'cd ~/dotfiles_nix && nix build .#nixosConfigurations.akari.config.system.build.toplevel --no-link --print-out-paths > ~/.local/state/akari-build.log 2>&1; echo "EXIT=$?" >> ~/.local/state/akari-build.log'
```

---

## 8. 変更したら

1. `nix fmt` (nixfmt-rfc-style) で整形
2. 評価を通す
3. コミット

```bash
git add -A
git -c user.name="meitetu" -c user.email="meitetu@users.noreply.github.com" commit -m "..."
```

---

## 9. 参考リンク

- NixOS マニュアル: https://nixos.org/manual/nixos/stable/
- Home Manager オプション: https://nix-community.github.io/home-manager/options.xhtml
- nixpkgs 検索: https://search.nixos.org/packages
- Gaze (顔認証): https://gaze.gundulabs.com/
- Quickshell: https://quickshell.org/
- Hyprland Wiki: https://wiki.hypr.land/
- Orca IDE: https://orca.dev/
- Command Code: https://commandcode.ai/
