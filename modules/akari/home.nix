{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.akari;
  src = ../../modules/akari;

  # Hyprland の設定 (autostart / keybinds / hypridle) は
  # `$HOME/.local/bin/akari-*` を直接呼ぶため、スクリプトを配置する。
  # `#!/usr/bin/env bash` を NixOS の bash に書き換えるため、
  # store にコピーして patchShebangs を通す。
  akariScripts = pkgs.runCommandLocal "akari-scripts" { } ''
    mkdir -p $out/bin
    cp -a ${src}/bin/. $out/bin/
    chmod +x $out/bin/*
    patchShebangs $out/bin
  '';

  scriptFiles = lib.listToAttrs (
    map (name: {
      name = ".local/bin/${name}";
      value.source = "${akariScripts}/bin/${name}";
    }) (builtins.attrNames (builtins.readDir "${src}/bin"))
  );
in {
  options.programs.akari = {
    enable = lib.mkEnableOption "Akari Hoshizaki desktop theme (home-manager)";

    wallpaper = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Wallpaper image path (absolute, resolved at activation time).
        Symlinked to ~/.local/share/wallpapers/akari.jpg so Hyprland,
        Hyprlock and the Quickshell lock screen pick it up.
        A plain string is used instead of `types.path` because the image may
        live outside the Nix store (e.g. /mnt/WDDATA/...), which `types.path`
        rejects in pure evaluation.
      '';
    };

    enableHyprland = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Deploy the Akari Hyprland configuration.";
    };
  };

  config = lib.mkIf cfg.enable {
    # --- Scripts ----------------------------------------------------------
    home.packages = with pkgs; [
      jq
      python3
      grim
      slurp
      wl-clipboard
      cliphist
      brightnessctl
      playerctl
      libnotify
      wofi
      quickshell
      kitty
      cava
      # アイコンテーマ。ホスト側からも参照できるようにパッケージを入れる。
      papirus-icon-theme
      qt6Packages.qt6ct
    ];

    home.file = lib.mkMerge [
      scriptFiles
      # polkit 認証エージェント。NixOS では /usr/lib に無いので
      # パッケージの libexec から ~/.local/bin にリンクし、
      # akari-polkit がそれを見つけられるようにする。
      {
        ".local/bin/polkit-kde-authentication-agent-1".source =
          "${pkgs.kdePackages.polkit-kde-agent-1}/libexec/polkit-kde-authentication-agent-1";
      }
      (lib.mkIf cfg.enableHyprland {
        ".config/hypr/hyprland.lua".source = "${src}/config/hypr/hyprland.lua";
        ".config/hypr/modules".source = "${src}/config/hypr/modules";
        ".config/hypr/hyprlock.conf".source = "${src}/config/hypr/hyprlock.conf";
        ".config/hypr/hypridle.conf".source = "${src}/config/hypr/hypridle.conf";
      })
    ];

    # --- Theme files ------------------------------------------------------
    xdg.configFile = {
      "quickshell/akari".source = "${src}/config/quickshell/akari";
      "wofi/config".source = "${src}/config/wofi/config";
      "wofi/style.css".source = "${src}/config/wofi/style.css";
      "kitty/kitty.conf".source = "${src}/config/kitty/kitty.conf";
      "kitty/tab_bar.py".source = "${src}/config/kitty/tab_bar.py";
      "cava/config".source = "${src}/config/cava/config";
      "btop/btop.conf".source = "${src}/config/btop/btop.conf";
      "btop/themes/akari-star.theme".source = "${src}/config/btop/themes/akari-star.theme";
      "fastfetch/config.jsonc".source = "${src}/config/fastfetch/config.jsonc";
      "fastfetch/akari-star.txt".source = "${src}/config/fastfetch/akari-star.txt";
      "fontconfig/fonts.conf".source = "${src}/config/fontconfig/fonts.conf";
      "fcitx5/conf/classicui.conf".source = "${src}/config/fcitx5/conf/classicui.conf";
      "satty/config.toml".source = "${src}/config/satty/config.toml";

      # Thunar の「展開」メニューが使うアーカイブマネージャ。
      # これが無いと thunar-archive-plugin が
      # "No suitable archive manager found" になる。
      "xfce4/helpers.rc".text = ''
        ArchiveManager=xarchiver
        FileManager=thunar
      '';

      # nwg-displays の保存先を user-monitors.lua にする。
      # 既定は ~/.config/hypr/monitors.lua で、これは
      # modules/monitors.lua (リポジトリ管理) に読まれないため、
      # GUI で変えても反映されない。user-monitors.lua なら
      # modules/monitors.lua が最優先で読み込む。
      "applications/nwg-displays.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=Displays Settings
        Comment=Output configuration utility
        Exec=nwg-displays -m %h/.config/hypr/user-monitors.lua
        Icon=nwg-displays
        Terminal=false
        Categories=Settings;DesktopSettings;GTK;
        Keywords=monitor;display;screen;resolution;
      '';

      # KDE アプリ (Dolphin / Kate / Ark ...) は GTK の settings.ini ではなく
      # kdeglobals を見る。アイコンテーマとフォントをここで指定する。
      # UI フォントは Noto Sans (JetBrains Mono はコード用なので使わない)。
      "kdeglobals".text = ''
        [Icons]
        Theme=Papirus-Dark

        [General]
        ColorScheme=BreezeDark
        font=Noto Sans,10,-1,5,50,0,0,0,0,0
        menuFont=Noto Sans,10,-1,5,50,0,0,0,0,0
        toolBarFont=Noto Sans,9,-1,5,50,0,0,0,0,0
        smallestReadableFont=Noto Sans,8,-1,5,50,0,0,0,0,0
        fixed=JetBrainsMono Nerd Font,10,-1,5,50,0,0,0,0,0

        [WM]
        activeFont=Noto Sans,10,-1,5,50,0,0,0,0,0
      '';
    };

    xdg.dataFile = lib.mkMerge [
      {
        "fcitx5/themes/akari-star".source =
          "${src}/local-share/fcitx5/themes/akari-star";
      }
    ];

    # 壁紙は Nix 管理外 (NTFS など) にあることが多いので、store に取り込まず
    # activation 時に symlink を張る。xdg.dataFile だと絶対パスを pure eval で
    # 拒否されるため、ここだけ home.activation を使う。
    home.activation.linkWallpaper = lib.mkIf (cfg.wallpaper != null) (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        target="$HOME/.local/share/wallpapers/akari.jpg"
        source=${lib.escapeShellArg cfg.wallpaper}
        if [ -e "$source" ]; then
          run mkdir -p "$(dirname "$target")"
          run ln -sfn "$source" "$target"
        else
          echo "akari: wallpaper not found: $source" >&2
        fi
      ''
    );
  };
}
