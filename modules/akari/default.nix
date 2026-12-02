{
  config,
  lib,
  pkgs,
  inputs,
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

    vr = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Install PCVR extras: WiVRn (OpenXR streaming to a standalone headset)
        with WayVR (Wayland desktop inside VR) as the default application.
        Requires the `gaming` option for Steam integration.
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
      # Thunar の smb:// は gvfs の gvfsd-smb 経由で動く。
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

    # ------------------------------------------------------------------------
    # KWallet
    #
    # Dolphin の smb:// (NAS) や KDE アプリのパスワード保存に使われる。
    # kwalletd が動いていないと Dolphin が
    # "Communication with the local password server failed" で接続できない。
    # ------------------------------------------------------------------------

    # ログイン時に PAM 経由で kdewallet を自動アンロックする。
    security.pam.services.gdm-password.kwallet.enable = true;
    security.pam.services.login.kwallet.enable = true;

    # リムーバブルメディアで使うファイルシステム。
    # exfat: SD カード / Ventoy USB など。ntfs: Windows ドライブ
    # (6.18 カーネルでは ntfs3g が選ばれる)。
    boot.supportedFilesystems = [
      "exfat"
      "ntfs-3g"
      "vfat"
    ];

    networking.networkmanager = {
      enable = true;
    };

    # ------------------------------------------------------------------------
    # DNS
    #
    # systemd-resolved は使わない。
    # 有効にすると /etc/nsswitch.conf が `resolve [!UNAVAIL=return]` になり、
    # resolved が DNSSEC 検証失敗 (SERVFAIL) を返した時点で glibc が
    # dns にフォールバックせず、名前解決が全滅する (実際に踏んだ)。
    # ここは NetworkManager + resolvconf の素直な構成のままにする。
    #
    # DHCP が配る DNS のうち 192.168.247.254 は EDNS クエリに FORMERR を
    # 返すため、信頼できる DNS を前に挿しておく。
    # ------------------------------------------------------------------------
    networking.networkmanager.insertNameservers = [
      "1.1.1.1"
      "8.8.8.8"
    ];

    # EDNS0 を resolv.conf に書かない (壊れたルータ対策)。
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
        # Dolphin (KDE アプリ) のパスワード保存に KWallet の portal が要る。
        kdePackages.kwallet
      ];
      config.common.default = [ "hyprland" "gtk" ];
    };

    # KWallet の D-Bus サービス (org.kde.kwalletd6) をシステムに登録する。
    # これが無いと kwalletd6 が D-Bus 起動できず、Dolphin が
    # "Communication with the local password server failed" になる。
    services.dbus.packages = [ pkgs.kdePackages.kwallet ];

    # ------------------------------------------------------------------------
    # Flatpak
    #
    # Sober (Roblox クライアント) は Flathub でしか配布されていないため、
    # Flatpak を有効にする。ストア (gnome-software) は入れず、
    # CLI の `flatpak` だけで運用する。
    #
    # 注意: NixOS の services.flatpak は enable だけで、リポジトリ登録や
    # アプリの宣言的インストールは提供していない。以下は手動で行う:
    #
    #   flatpak remote-add --if-not-exists flathub \
    #     https://dl.flathub.org/repo/flathub.flatpakrepo
    #   flatpak install flathub org.vinegarhq.Sober
    #
    # アプリは Nix 管理外 (~/.local/share/flatpak) に入る。
    # 消すときは flatpak uninstall --unused と flatpak remote-delete flathub。
    # ------------------------------------------------------------------------
    services.flatpak.enable = true;

    # ------------------------------------------------------------------------
    # Japanese input (fcitx5 + Sweet IME)
    # ------------------------------------------------------------------------
    i18n.inputMethod = {
      enable = true;
      type = "fcitx5";

      fcitx5.addons = with pkgs; [
        # Sweet IME: Rust 製の日本語入力。Mozc より変換が速く、
        # 任意で zenz (GPT-2) による候補の並べ替えができる。
        inputs.sweet-ime.packages.${pkgs.stdenv.hostPlatform.system}.default
        fcitx5-gtk
        qt6Packages.fcitx5-configtool
        qt6Packages.fcitx5-qt
      ];

      # Wayland ネイティブの IM フロントエンドを使う。
      # true だと NixOS は GTK_IM_MODULE / QT_IM_MODULE を設定しない
      # (Wayland の text-input-v3 を直接使う)。
      # false のままだと X11 用の値が入り、fcitx5 が
      # 「Wayland なのにレガシーな IM が有効」と診断通知を出し続ける。
      fcitx5.waylandFrontend = true;

      # 日本語入力の切り替えは半角/全角キー (Zenkaku_Hankaku)。
      # 既定の Ctrl+Space も残しておく。
      fcitx5.settings.globalOptions."Hotkey/TriggerKeys" = {
        "0" = "Zenkaku_Hankaku";
        "1" = "Control+space";
      };

      # 変換・無変換キーでも IME のオン/オフ・変換を操作できるようにする。
      fcitx5.settings.globalOptions."Hotkey/EnableKey" = {
        "0" = "Henkan";
      };

      # 入力メソッドのグループ。日本語 (sweet-ime) と英語
      # (keyboard-us) を半角/全角キーでトグルできる状態にする。
      # 先頭が無効状態になるので、keyboard-us を 0、sweet-ime を 1 に置く。
      fcitx5.settings.inputMethod = {
        "Groups/0" = {
          Name = "デフォルト";
          "Default Layout" = "us";
          DefaultIM = "sweetime";
        };
        "Groups/0/Items/0" = {
          Name = "keyboard-us";
          Layout = "";
        };
        # Sweet IME のアドオン名は sweetime (addon/sweetime.conf)。
        "Groups/0/Items/1" = {
          Name = "sweetime";
          Layout = "";
        };
        GroupOrder."0" = "デフォルト";
      };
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
      # UI (sans-serif/serif) は Noto Sans 系。
      # JetBrains Mono はコード用の等幅フォントなので UI には使わない
      # (monospace だけ JetBrains、Nerd Font のアイコン用グリフもここで拾う)。
      # 注意: ここが実質的な最終決定権を持つ。~/.config/fontconfig/fonts.conf
      # のエイリアスより優先されるので、両方を揃えておく。
      fontconfig.defaultFonts = {
        monospace = [ "JetBrainsMono Nerd Font" "Noto Sans Mono CJK JP" ];
        sansSerif = [ "Noto Sans" "Noto Sans CJK JP" ];
        serif = [ "Noto Serif" "Noto Serif CJK JP" ];
        emoji = [ "Noto Color Emoji" ];
      };
    };

    # ------------------------------------------------------------------------
    # GTK / アイコンテーマ
    #
    # gsettings (org.gnome.desktop.interface icon-theme) を動かすには
    # GNOME の GSettings スキーマが必要。これが無いと
    # "スキーマがインストールされていません" になり、アイコンテーマの
    # 切り替えが反映されない。
    # ------------------------------------------------------------------------
    programs.dconf.enable = true;

    # ------------------------------------------------------------------------
    # Face authentication (Gaze)
    # ------------------------------------------------------------------------
    services.gaze = lib.mkIf cfg.faceAuth {
      enable = true;
      gui.enable = true;
      pam.defaultServices = [ "sudo" "polkit-1" "hyprlock" ];

      # 既定の mutableConfig = true だと /etc/gaze/config.toml は
      # 「初回のみ生成」になり、既存ファイルは上書きされない。
      # カメラの指定を Nix 側で管理したいので読み取り専用にする。
      mutableConfig = false;

      settings = {
        # ELECOM 2MP Webcam (VID:PID 056e:701e)。
        # rgb と ir が同じ VID:PID なので usb: 指定では区別できない。
        # /dev/video* の番号は差し替えで変わりうるが、
        # このカメラは常に 同じ UVC デバイスの 2 ストリームとして現れる。
        #
        #   video2 = MJPG (カラー)
        #   video4 = GREY (赤外線)
        cameras = {
          rgb = "/dev/video2";
          ir = "/dev/video4";
        };
      };
    };

    security.pam.services.hyprlock.gaze = lib.mkIf cfg.faceAuth {
      enable = true;
      simultaneous = true;
    };

    # ------------------------------------------------------------------------
    # Packages
    # ------------------------------------------------------------------------
    # Thunar の「展開」メニューは thunar-archive-plugin が提供する。
    # 有効化には THUNARX_DIRS が必要 (config/hypr/modules/env.lua で設定)。
    # ここでは thunar-archive-plugin 同梱の *.tap を参照できるよう
    # libexec をリンクしておく。
    environment.pathsToLink = [ "/libexec" ];

    # ------------------------------------------------------------------------
    # 自前で包んだパッケージ
    #
    # nixpkgs に無い / 上流が flake を出していないものは pkgs/ に置き、
    # overlay で pkgs.<name> として生やして systemPackages から使う。
    # ------------------------------------------------------------------------
    nixpkgs.overlays = [
      (final: prev: {
        # Orca IDE (https://orca.dev) — 公式 .deb を展開したもの。
        orca-ide = prev.callPackage ../../pkgs/orca-ide { };
        # Command Code (https://commandcode.ai) — npm パッケージ。
        # unfree (UNLICENSED) なので programs.akari 側で許可している。
        command-code = prev.callPackage ../../pkgs/command-code { };
      })
    ];

    environment.systemPackages = with pkgs;
      [
        # --- Compositor / shell ------------------------------------------
        hyprland
        quickshell
        kitty
        awww
        swaybg

        # --- AI エージェント ---------------------------------------------
        # Orca IDE は自前の .deb を包んだもの (上の overlay を参照)。
        # 既存の opencode を自動検出して、そのままエージェントとして使える。
        orca-ide
        # Google のエージェント型 TUI クライアント (Binary 名: agy)。
        # nixpkgs の antigravity-ide は GUI 版で、CLI 版は別パッケージ。
        antigravity-cli
        # Command Code (npm)。unfree なので下で明示的に許可する。
        command-code
        # OpenAI Codex CLI (https://github.com/openai/codex)。
        # nixpkgs にある Rust 実装の CLI 版。コマンド名は codex。
        codex
        # Anthropic Claude Code CLI。unfree なので下で明示的に許可する。
        # コマンド名は claude。
        claude-code

        # --- Session helpers ---------------------------------------------
        hypridle
        hyprsunset
        kdePackages.polkit-kde-agent-1
        # Dolphin の NAS (smb://) / KDE アプリのパスワード保存に必須。
        # 無いと "Communication with the local password server failed" になる。
        kdePackages.kwallet
        kdePackages.kwallet-pam
        networkmanagerapplet
        pavucontrol
        playerctl
        brightnessctl
        wireplumber
        libnotify

        # --- Clipboard / screenshots / recording -------------------------
        wl-clipboard
        cliphist
        wl-clip-persist
        grim
        slurp
        satty
        # 撮ったスクショにその場で注釈を入れる (grim と組み合わせる)
        swappy
        # 画面録画。VAAPI ハードウェアエンコードに強い (wf-recorder と併用可)
        wl-screenrec
        # 動画/音声のダウンロード。VRChat の動画 URL の確認にも使える
        yt-dlp

        # --- Utilities ---------------------------------------------------
        jq
        python3
        # gsettings が動くようにする (アイコンテーマ切り替えに必要)
        gsettings-desktop-schemas
        dconf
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
        # `gio` と `gsettings`。
        # gio は gvfs のマウント操作 (gio mount smb://...) に、
        # gsettings は Quickshell の Theme.qml が使う。
        glib
        # SMB クライアント本体。gvfsd-smb が裏で使う。
        samba
        file-roller
        p7zip
        # zip の作成 (7z/unzip はあるが zip コマンドが無かった)
        zip
        unzip
        # Thunar の「展開」プラグインは Xfce 系のアーカイブマネージャを
        # 優先して探す。file-roller だけだと認識されないことがある。
        xarchiver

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
        lazygit
        shellcheck
        gh
      ]
      ++ lib.optionals cfg.everydayApps (with pkgs; [
        floorp-bin
        mpv
        imv
        # PDF ビューア (okular の代替)。軽量で vim キーバインド。
        zathura
        telegram-desktop
        vesktop
        obs-studio
        qbittorrent
        remmina

        # --- ファイルマネージャ / アーカイブ -------------------------------
        # KDE アプリは使わない方針。Dolphin は KWallet 依存で SMB が繋がらず、
        # Thunar (gvfs 経由) に移行済み。
        thunar
        thunar-archive-plugin
        thunar-volman
        xarchiver

        # --- アイコンテーマ ---------------------------------------------
        papirus-icon-theme

        # Windows の .ani カーソルを Xcursor に変換する (nanahira テーマ用)。
        win2xcur

        # --- ディスプレイ設定 (単体で動くもの) -----------------------------
        # KDE の systemsettings/kscreen の代わり。wlr-randr は既に入っている。
        # arandr は X11 用なので使わない。GUI で見たい場合は nwg-displays。
        nwg-displays
      ])
      ++ lib.optionals cfg.gaming (with pkgs; [
        prismlauncher
        protonup-qt
        lutris
        wineWow64Packages.stable
        winetricks
        # Bottles: Wine の「ボトル」(prefix) を GUI で管理する。
        # wine の上に載るフロントエンドで、ランタイム(wine のビルド)は
        # 自分でダウンロードして prefix ごとに切り替えられる。
        # nixpkgs 版は Flatpak の sandbox 外で動くため起動時に
        # "Unsupported Environment" を出す。removeWarningPopup で消す。
        (bottles.override { removeWarningPopup = true; })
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

    # ------------------------------------------------------------------------
    # direnv + nix-direnv
    #
    # `cd` するだけで flake/devShell 環境に入る。
    # プロジェクト直下に .envrc を置いて `direnv allow` する運用。
    # ------------------------------------------------------------------------
    programs.direnv = {
      enable = true;
      nix-direnv.enable = true;
      # シェル統合は Home Manager 側 (zsh) で有効化する。
      # ここで enableZshIntegration を立てると両方から書き込まれて衝突する。
    };

    # Steam は programs.steam 経由で入れる (udev ルール / 32bit ドライバ /
    # gamescope セッションが一緒に入る)。
    programs.steam = lib.mkIf cfg.gaming {
      enable = true;
      remotePlay.openFirewall = true;
      localNetworkGameTransfers.openFirewall = true;
      gamescopeSession.enable = true;

      # nixpkgs の Steam は FHS 環境の /etc/profile に
      #   export GTK_IM_MODULE='xim'
      # を書き込む。Steam は起動時に /etc/profile を source するため、
      # Hyprland セッションの GTK_IM_MODULE=fcitx が xim で上書きされ、
      # Steam / VRChat で日本語入力ができなくなる (xim は X11 用)。
      # extraProfile は profile の末尾に追記されるので、ここで戻す。
      package = pkgs.steam.override {
        extraProfile = ''
          export GTK_IM_MODULE=fcitx
          export XMODIFIERS=@im=fcitx
        '';
      };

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

    # ------------------------------------------------------------------------
    # VR (WiVRn + WayVR)
    # ------------------------------------------------------------------------
    # WiVRn: スタンドアロン HMD (Quest など) に OpenXR をストリーミングする。
    # Monado をランタイムとして同梱する。
    services.wivrn = lib.mkIf cfg.vr {
      enable = true;

      # ヘッドセットから自動でサーバに繋げる
      autoStart = true;

      # WiVRn の TCP/UDP 9757 を開放 (ヘッドセットと PC が同一 LAN の場合)
      openFirewall = true;

      # 非同期リプロジェクション用に CAP_SYS_NICE を与える
      highPriority = true;

      # Steam のゲームをヘッドセット内のランチャーから起動できるようにする
      steam.importOXRRuntimes = true;

      # ヘッドセット内ランチャーで最初から WayVR を選べるようにする
      config = {
        enable = true;
        json = {
          application = [ pkgs.wayvr ];
        };
      };
    };

    # Steam / PrismLauncher / Heroic は unfree
    # command-code は npm 配布のプロプライエタリ (UNLICENSED)。
    # claude-code は Anthropic のプロプライエタリ CLI。
    nixpkgs.config.allowUnfreePredicate = pkg:
      builtins.elem (lib.getName pkg) [
        "steam"
        "steam-unwrapped"
        "prismlauncher"
        "prismlauncher-unwrapped"
        "heroic"
        "heroic-unwrapped"
        "lutris"
        "command-code"
        "antigravity-cli"
        "claude-code"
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
