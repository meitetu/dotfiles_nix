#!/usr/bin/env bash
# ============================================================================
# setup-wddata: /dev/sdb (WDC WD1005FBYZ 1TB) に NTFS パーティション
# "WDDATA" を作成する。既存の GPT テーブルは上書きする。
#
#   sudo ./setup-wddata.sh          # 確認プロンプトあり
#   sudo ./setup-wddata.sh --yes    # 確認なし (CI 用)
#
# 注意: /dev/sdb 上のデータはすべて消える。
# ============================================================================
set -euo pipefail

DISK="${DISK:-/dev/sdb}"
LABEL="WDDATA"
ASSUME_YES=0

for arg in "$@"; do
    case "$arg" in
        -y | --yes) ASSUME_YES=1 ;;
        -h | --help)
            sed -n '2,12p' "$0"
            exit 0
            ;;
        *)
            echo "unknown argument: $arg" >&2
            exit 2
            ;;
    esac
done

[ "$(id -u)" -eq 0 ] || {
    echo "root で実行してください (sudo $0)" >&2
    exit 1
}
[ -b "$DISK" ] || {
    echo "$DISK はブロックデバイスではありません" >&2
    exit 1
}

MODEL=$(cat "/sys/class/block/$(basename "$DISK")/device/model" 2>/dev/null || echo unknown)
SIZE=$(blockdev --getsize64 "$DISK" | awk '{printf "%.0f GiB", $1/1024/1024/1024}')

echo "対象: $DISK ($MODEL, $SIZE)"
echo "これから GPT を作り直し、NTFS パーティション '$LABEL' を作成します。"
echo "このディスク上のデータはすべて失われます。"
if [ "$ASSUME_YES" -ne 1 ]; then
    read -r -p "続行しますか? [yes/NO]: " ans
    [ "$ans" = "yes" ] || {
        echo "中止しました"
        exit 1
    }
fi

echo "[1/4] 既存のマウントを解除"
for mp in $(findmnt -rn -S "$DISK" -o TARGET 2>/dev/null); do
    umount "$mp" || true
done
swapoff "${DISK}"* 2>/dev/null || true

echo "[2/4] GPT テーブルを作成 (単一パーティション)"
# 1MiB のアライメントを確保して残り全部を 1 パーティションに。
sfdisk --wipe always "$DISK" <<EOF
label: gpt
label-id: random
start=2048, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="$LABEL"
EOF

echo "[3/4] カーネルにパーティションテーブルを再読込"
blockdev --rereadpt "$DISK" 2>/dev/null || true
udevadm settle

PART="${DISK}1"
for _ in $(seq 1 20); do
    [ -b "$PART" ] && break
    sleep 0.2
done
[ -b "$PART" ] || {
    echo "$PART が現れませんでした" >&2
    exit 1
}

echo "[4/4] NTFS でフォーマット (ラベル: $LABEL)"
mkfs.ntfs -f -L "$LABEL" -Q "$PART"

udevadm settle
blkid "$PART"
ls -l "/dev/disk/by-label/$LABEL" 2>/dev/null || true

echo
echo "完了。次は NixOS 設定を反映してください:"
echo "  cd ~/dotfiles_nix && sudo nixos-rebuild switch --flake .#akari"
echo "  systemctl daemon-reload"
echo "  ls /mnt/WDDATA"
