# akari snapshot (2026-12-02)

State of the running machine that is **not** managed by Nix, captured before
switching this PC back to Windows. At capture time `/run/current-system` was
identical to the output of this repository's `nixosConfigurations.akari`
(`nixos-system-akari-27.05.20261128.016fbd6`), so the Nix side needs nothing
extra.

| Path | What |
| :--- | :--- |
| `hardware-configuration.nix` | Copy of the gitignored hardware config of this PC. Regenerate on new hardware. |
| `config/` | Hand-edited / app-written files under `~/.config` (monitors via nwg-displays, Thunar custom actions, fcitx5 profile, Sweet IME, dartgui, Sonora, OpenRGB, WiVRn, WayVR, opencode, ProtonUp-Qt). |
| `flatpak-apps.txt` | Flatpak apps installed from Flathub (Cemu, Sober). |
| `nix-profile.txt` | Packages that were in `nix profile`; now declared in `hosts/akari/home.nix`. |
| `restore.sh` | Copies `config/` (without overwriting) and reinstalls the flatpak apps. |

## Not included (on purpose)

- Secrets: `~/.config/opencode/service.json`, `~/.codex/auth.json`,
  `~/.config/gh/hosts.yml`, `~/.ssh`, `~/.config/pmos/storage-keys.env`, etc.
- Agent work history (Orca, Claude Code, Codex, Gemini, Copilot, Command Code,
  opencode). These were archived to the WDDATA drive:

  ```
  /mnt/WDDATA/LinuxBackup-20261202/agent-history/
    orca.tar.zst          ~/orca, ~/.orca, ~/.config/orca
    claude.tar.zst        ~/.claude, ~/.claude.json
    codex.tar.zst         ~/.codex
    other-agents.tar.zst  ~/.gemini ~/.copilot ~/.commandcode ~/.code ~/.agents
                          ~/.config/opencode ~/.config/antigravity ~/artifacts
                          ~/CLAUDE.md ~/AGENTS.md
    SHA256SUMS
  ```

  Restore with `tar -I zstd -xpf <archive> -C ~` (archives keep paths
  relative to `$HOME`).
