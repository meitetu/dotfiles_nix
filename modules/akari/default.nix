{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.akari;
in {
  options.programs.akari = {
    enable = lib.mkEnableOption "Akari Hoshizaki desktop environment";

    wallpaper = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        Wallpaper image. Exposed at /etc/akari/wallpaper.jpg so it can be
        linked into ~/.local/share/wallpapers/akari.jpg.
      '';
    };

    everydayApps = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Install everyday applications (browser, file manager, media
        players, editor, ...).
      '';
    };

    faceAuth = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Face authentication via Gaze (gazed + pam_gaze). Wires face auth into
        sudo, polkit and hyprlock with the password as a fallback.
        Enroll with `gaze add-face default` after the first rebuild.
      '';
    };

    gaming = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Install gaming extras (Steam with gamescope session, PrismLauncher,
        Heroic, Lutris, Wine, mangohud, gamemode).
        Steam and Heroic are unfree; this also allows them.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # ------------------------------------------------------------------------
    # Compositor
    # ------------------------------------------------------------------------
    programs.hyprland = {
      enable = true;
      xwayland.enable = true;
    };

    programs.hyprlock.enable = true;

    # ------------------------------------------------------------------------
    # System services
    # ------------------------------------------------------------------------
    services = {
      displayManager.gdm.enable = lib.mkDefault true;

      # USB メモリ / 外付けドライブのマウント。
      # udisks2 が無いとファイルマネージャからも udisksctl からも
      # リムーバブルデバイスをマウントできない。
      udisks2.enable = true;

      # リムーバブルメディアの列挙・ゴミ箱などのユーザー空間
      # ファイルシステム支援 (gvfs は udisks2 も有効化する)。
      gvfs.enable = true;

      pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = true;
        pulse.enable = true;
      };

      gnome.gnome-keyring.enable = true;
      upower.enable = true;
    };

    # リムーバブルメディアで使うファイルシステム。
    # exfat: SD カード / Ventoy USB など。ntfs: Windows ドライブ
    # (6.18 カーネルでは ntfs3g が選ばれる)。
    boot.supportedFilesystems = [
      "exfat"
      "ntfs"
      "vfat"
    ];

    networking.networkmanager = {
      enable = true;

      # DNS は systemd-resolved に任せる。
      # NetworkManager がリンクごとの DNS を D-Bus 経由で resolved に渡すので、
      # DHCP が完了した時点で自動的に反映される (resolv.conf を手書き不要)。
      dns = "systemd-resolved";

      # DHCP が配る DNS (192.168.247.254 / .90) の .254 は EDNS クエリに
      # FORMERR を返す。信頼できる DNS を先頭に置いておく。
      insertNameservers = [
        "1.1.1.1"
        "8.8.8.8"
      ];
    };

    # systemd-resolved: ローカル DNS スタブ (/etc/resolv.conf) を管理する。
    # fallbackDns は DHCP から DNS が来なかった場合の保険。
    services.resolved = {
      enable = true;
      settings.Resolve = {
        FallbackDNS = [ "1.1.1.1" "8.8.8.8" ];
        DNSSEC = "allow-downgrade";
      };
    };

    # resolv.conf に edns0 を書かない。
    # glibc が EDNS 付きで問い合わせると、上の壊れたルータが FORMERR を返し
    # タイムアウトすることがあるため無効化する。
    networking.resolvconf.dnsExtensionMechanism = false;

    security = {
      polkit.enable = true;
      rtkit.enable = true;
    };

    xdg.portal = {
      enable = true;
      extraPortals = with pkgs; [
        xdg-desktop-portal-hyprland
        xdg-desktop-portal-gtk
      ];
      config.common.default = [ "hyprland" "gtk" ];
    };

    # ------------------------------------------------------------------------
    # Japanese input (fcitx5 + Mozc)
    # ------------------------------------------------------------------------
    i18n.inputMethod = {
      enable = true;
      type = "fcitx5";
      fcitx5.addons = with pkgs; [
        fcitx5-mozc
        fcitx5-gtk
        qt6Packages.fcitx5-configtool
        qt6Packages.fcitx5-qt
      ];
    };

    # ------------------------------------------------------------------------
    # Fonts
    # ------------------------------------------------------------------------
    fonts = {
      enableDefaultPackages = true;
      packages = with pkgs; [
        nerd-fonts.jetbrains-mono
        noto-fonts-cjk-sans
        noto-fonts-color-emoji
        material-symbols
        noto-fonts
        dejavu_fonts
        liberation_ttf
      ];
      fontDir.enable = true;
      fontconfig.defaultFonts = {
        monospace = [ "JetBrainsMono Nerd Font" "Noto Sans Mono CJK JP" ];
        sansSerif = [ "Noto Sans" "Noto Sans CJK JP" ];
        serif = [ "Noto Serif" "Noto Serif CJK JP" ];
        emoji = [ "Noto Color Emoji" ];
      };
    };

    # ------------------------------------------------------------------------
    # Face authentication (Gaze)
    # ------------------------------------------------------------------------
    services.gaze = lib.mkIf cfg.faceAuth {
      enable = true;
      gui.enable = true;
      pam.defaultServices = [ "sudo" "polkit-1" "hyprlock" ];
    };

    security.pam.services.hyprlock.gaze = lib.mkIf cfg.faceAuth {
      enable = true;
      simultaneous = true;
    };

    # ------------------------------------------------------------------------
    # Packages
    # ------------------------------------------------------------------------
    environment.systemPackages = with pkgs;
      [
        # --- Compositor / shell ------------------------------------------
        hyprland
        quickshell
        kitty
        awww
        swaybg

        # --- Session helpers ---------------------------------------------
        hypridle
        hyprsunset
        kdePackages.polkit-kde-agent-1
        networkmanagerapplet
        pavucontrol
        playerctl
        brightnessctl
        wireplumber
        libnotify

        # --- Clipboard / screenshots -------------------------------------
        wl-clipboard
        cliphist
        wl-clip-persist
        grim
        slurp
        wf-recorder
        satty

        # --- Utilities ---------------------------------------------------
        jq
        python3
        wofi
        fd
        bat
        htop
        btop
        fastfetch
        ncdu
        smartmontools
        wlr-randr
        xdg-utils
        file-roller
        p7zip

        # --- Shell / editor ----------------------------------------------
        zsh
        starship
        sheldon
        neovim
        opencode
        git
        tmux
        fzf
        zoxide
        direnv
        lazygit
        shellcheck
        gh
      ]
      ++ lib.optionals cfg.everydayApps (with pkgs; [
        floorp-bin
        mpv
        imv
        telegram-desktop
        vesktop
        obs-studio
        qbittorrent
        remmina

        # --- KDE applications -------------------------------------------
        kdePackages.dolphin
        kdePackages.kate
        kdePackages.ark
        kdePackages.spectacle
        kdePackages.ksshaskpass
        kdePackages.filelight
        kdePackages.gwenview
        kdePackages.okular
        kdePackages.kwalletmanager
        # kscreen / print-manager の KCM は systemsettings から開くため必須
        kdePackages.systemsettings
        kdePackages.kscreen
        kdePackages.print-manager
      ])
      ++ lib.optionals cfg.gaming (with pkgs; [
        prismlauncher
        protonup-qt
        lutris
        wineWow64Packages.stable
        winetricks
        heroic
        mangohud
        gamescope
        vulkan-tools
        mesa-demos
      ]);

    # ------------------------------------------------------------------------
    # Gaming
    # ------------------------------------------------------------------------
    # gamemode: gamemoded を CAP_SYS_NICE 付きラッパーで起動し、
    # CPU ガバナを performance に切り替えられるようにする。
    programs.gamemode.enable = lib.mkIf cfg.gaming true;

    # Steam は programs.steam 経由で入れる (udev ルール / 32bit ドライバ /
    # gamescope セッションが一緒に入る)。
    programs.steam = lib.mkIf cfg.gaming {
      enable = true;
      remotePlay.openFirewall = true;
      localNetworkGameTransfers.openFirewall = true;
      gamescopeSession.enable = true;

      # VRChat の動画プレイヤーは Windows Media Foundation (mfplat) を使う。
      # 素の Wine/Proton 実装では RTSP / HLS ライブ配信が再生できないため、
      # mfplat 修正入りの Proton-RTSP を protonup-qt で入れる。
      # ここでは既定の互換ツールとして GE-Proton を配布しておく。
      extraCompatPackages = with pkgs; [
        proton-ge-bin
      ];
    };

    # ゲーム用の 32bit グラフィックス / コントローラ
    hardware.steam-hardware.enable = lib.mkIf cfg.gaming true;

    # Steam / PrismLauncher / Heroic は unfree
    nixpkgs.config.allowUnfreePredicate = pkg:
      builtins.elem (lib.getName pkg) [
        "steam"
        "steam-unwrapped"
        "prismlauncher"
        "prismlauncher-unwrapped"
        "heroic"
        "heroic-unwrapped"
        "lutris"
      ];

    # ------------------------------------------------------------------------
    # Wallpaper
    # ------------------------------------------------------------------------
    environment.etc = lib.mkIf (cfg.wallpaper != null) {
      "akari/wallpaper.jpg".source = cfg.wallpaper;
    };

    # ------------------------------------------------------------------------
    # Session environment
    # ------------------------------------------------------------------------
    environment.sessionVariables = {
      NIXOS_OZONE_WL = "1";
      MOZ_ENABLE_WAYLAND = "1";
      ELECTRON_OZONE_PLATFORM_HINT = "auto";
      XDG_SESSION_TYPE = "wayland";
      XDG_CURRENT_DESKTOP = "Hyprland";
      LIBVA_DRIVER_NAME = lib.mkDefault "radeonsi";
    };

    programs.zsh.enable = true;
  };
}
