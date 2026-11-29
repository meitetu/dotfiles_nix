# Sweet IME の更新

`flake.nix` で `github:frost-1256/sweet-ime` を input にしているので、
更新は Nix の flake input を進めるだけ。手で入れたファイルは無い。

## 1. sweet-ime だけ更新する

```sh
cd ~/dotfiles_nix
nix flake update sweet-ime
sudo nixos-rebuild switch --flake .#akari
```

## 2. 全部の input を更新する

nixpkgs も動く (カーネルや他のパッケージも変わる) ので、変化が大きい。

```sh
cd ~/dotfiles_nix
nix flake update
sudo nixos-rebuild switch --flake .#akari
```

## 何が変わるか先に見る

```sh
# 上流の最新リビジョン (lock は書き換えない)
nix flake metadata --no-write-lock-file github:frost-1256/sweet-ime

# 今ロックしているリビジョン
nix flake metadata github:frost-1256/sweet-ime
```

`nix flake update` には `--dry-run` が無い。差分だけ見たいときは、
リポジトリをコピーしてそこで更新する。

```sh
cp -r ~/dotfiles_nix /tmp/flake-check && cd /tmp/flake-check
nix flake update sweet-ime
git diff flake.lock
```

新しい世代と今の世代の差分は `nvd` を入れると見やすい。

```sh
nix shell nixpkgs#nvd -c nvd diff /run/current-system \
  $(nix build --no-link --print-out-paths \
    ~/dotfiles_nix#nixosConfigurations.akari.config.system.build.toplevel)
```

## 戻す

```sh
nixos-rebuild list-generations          # 世代一覧
sudo nixos-rebuild --rollback switch    # 1 つ前の世代へ戻す
```

## 注意

- `sudo nixos-rebuild` なら root が trusted user になるので、
  `flake.nix` の `nixConfig` (sweet-ime の cachix) が有効になる。
  `--accept-flake-config` は要らない。
  一般ユーザーで `nix build` するときは、`sweet-ime.cachix.org` は
  `nix.settings.substituters` 側にも入れてあるのでそちらで効く。
- zenz モデル (`~/.local/share/sweet-ime/zenz.swz`) は Nix 管理外なので、
  `switch` しても消えない。上流でモデル形式が変わったときだけ
  `get-zenz.sh` を再実行する。
  ```sh
  $(nix build --no-link --print-out-paths github:frost-1256/sweet-ime)/share/sweet-ime/get-zenz.sh
  ```
- ユーザー設定 (`~/.config/sweet-ime/config.txt`、`user_dict.tsv`、
  `history.tsv`) も Nix 管理外で残る。
- QuickShell は自分のプロセスが読んでいる store パスを握っているので、
  `switch` のあとは `akari-ctl shell-reload` で読み直す。
- fcitx5 は `switch` 後に自動では再起動しない。
  `fcitx5 -r` か一度ログアウトして入れ替える。
