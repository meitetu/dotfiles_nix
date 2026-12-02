#!/usr/bin/env bash
# Restore the parts of the akari environment that Nix does not manage.
# Run after `sudo nixos-rebuild switch --flake ~/dotfiles_nix#akari`.
set -euo pipefail
cd "$(dirname "$0")"

echo "[1/3] ~/.config snapshot"
# -n: never overwrite files that already exist
cp -rn config/. "$HOME/.config/"

echo "[2/3] flatpak apps"
if command -v flatpak >/dev/null; then
    flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    while read -r app origin; do
        [ -n "$app" ] && flatpak install -y --noninteractive "$origin" "$app"
    done < flatpak-apps.txt
fi

echo "[3/3] agent history (WDDATA backup)"
B=/mnt/WDDATA/LinuxBackup-20261202/agent-history
if [ -d "$B" ]; then
    echo "  backups found in $B; extract manually, e.g.:"
    echo "    (cd $B && sha256sum -c SHA256SUMS)"
    echo "    tar -I zstd -xpf $B/orca.tar.zst -C \$HOME"
fi
