{ config, pkgs, inputs, ... }:
{
  home.username = "meitetu";
  home.homeDirectory = "/home/meitetu";
  home.stateVersion = "25.11";

  # Akari テーマ（Hyprland + Quickshell）
  programs.akari = {
    enable = true;
    enableHyprland = true;
    # WDDATA 上の壁紙。~/.local/share/wallpapers/akari.jpg に配置され、
    # Hyprland (awww) / Hyprlock / Quickshell のロック画面が参照する。
    # 壁紙は Picture/Wallpapers にまとめて置く運用 (写真と混ざらないように)。
    wallpaper = "/mnt/WDDATA/Picture/Wallpapers/149545359_p0.jpg";
  };

  # シェル
  programs.akariShell.enable = true;

  # プロンプト
  programs.akariStarship.enable = true;

  # エディタ
  programs.akariNvim.enable = true;

  # --------------------------------------------------------------------------
  # Git
  # --------------------------------------------------------------------------
  programs.git = {
    enable = true;
    settings = {
      user.name = "meitetu";
      user.email = "meitetu@example.com";
      init.defaultBranch = "main";
      pull.rebase = false;
    };
  };

  # --------------------------------------------------------------------------
  # Common home packages
  # --------------------------------------------------------------------------
  home.packages = with pkgs; [
    ripgrep
    tree
    wget
    curl
    unzip

    # 以前は `nix profile install` で入れていたもの (2026-12-02 に宣言化)
    android-tools
    nodejs
  ];

  # --------------------------------------------------------------------------
  # XDG ユーザーディレクトリ
  #
  # ダウンロード / ピクチャ を WDDATA (NTFS, /mnt/WDDATA) に置く。
  # ~/Downloads などは自動で作られるので、下の xdg.userDirs が
  # シンボリックリンクを作る (home-manager の xdg.userDirs.createDirectories)。
  # --------------------------------------------------------------------------
  xdg.userDirs = {
    enable = true;
    createDirectories = true;

    # stateVersion 25.11 では旧既定の true が使われる。
    # 警告を消すために明示する。true だと XDG_DOWNLOAD_DIR などが
    # 環境変数にも入り、シェルやアプリから $XDG_DOWNLOAD_DIR が使える。
    setSessionVariables = true;

    download = "/mnt/WDDATA/Download";
    pictures = "/mnt/WDDATA/Picture";

    # デスクトップは使わない。XDG_DESKTOP_DIR を $HOME にしておくと
    # サイドバーに "Desktop" が出ない (xdg.userDirs に null は渡せない)。
    desktop = "${config.home.homeDirectory}";
    documents = "${config.home.homeDirectory}/Documents";
    music = "${config.home.homeDirectory}/Music";
    videos = "${config.home.homeDirectory}/Videos";
    templates = "${config.home.homeDirectory}/Templates";
    publicShare = "${config.home.homeDirectory}/Public";
  };

  # --------------------------------------------------------------------------
  # GTK / アイコン
  #
  # Papirus を全アプリのアイコンテーマにする。gtk.iconTheme は
  # ~/.config/gtk-3.0/settings.ini と gtk-4.0 を作り、
  # gsettings (org.gnome.desktop.interface icon-theme) も設定する。
  # --------------------------------------------------------------------------
  gtk = {
    enable = true;
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
    # カーソルテーマ。nanahira は akari-cursor-install で
    # ~/.local/share/icons/nanahira に生成される。
    cursorTheme = {
      name = "nanahira";
      size = 24;
    };
  };

  # Qt アプリ (Dolphin, Kate など) も Papirus を参照するようにする。
  # qt.platformTheme = "gtk3" で GTK 側の設定を引き継ぐ。
  qt = {
    enable = true;
    platformTheme.name = "qt6ct";
    # qt6ct にアイコンテーマを明示する。
    # これが無いと Qt は既定 (Adwaita) にフォールバックし、
    # Quickshell のランチャーや KDE 系アプリのアイコンが Papirus にならない。
    qt6ctSettings = {
      Appearance = {
        icon_theme = "Papirus-Dark";
        style = "Breeze";
        standard_dialogs = "xdgdesktopportal";
      };
      Fonts = {
        general = "Noto Sans,10,-1,5,50,0,0,0,0,0";
        fixed = "JetBrainsMono Nerd Font,10,-1,5,50,0,0,0,0,0";
      };
      # Qt アプリのカーソル。Qt は XCURSOR_THEME も見るが、
      # 環境変数が無い経路 (KDE の D-Bus 経由など) もあるので明示する。
      Interface = {
        cursor_theme = "nanahira";
      };
    };
  };

  # XDG_CURRENT_DESKTOP が Hyprland なので、GTK は自動で
  # settings.ini を読む。念のため環境変数も入れておく。
  home.sessionVariables = {
    QT_QPA_PLATFORMTHEME = "qt6ct";
  };

  # Home Manager が ~/.local/bin に置くスクリプト (akari-ctl など) を
  # 引数なしで呼べるようにする。XDG 的には ~/.local/bin は
  # ユーザーの実行ファイル置き場だが、PATH は自動では入らない。
  home.sessionPath = [ "$HOME/.local/bin" ];

  # --------------------------------------------------------------------------
  # Thunar / GTK のサイドバー ("場所")
  #
  # 並び順はこのファイルの順序どおり。
  # XDG のダウンロード/ピクチャは user-dirs から自動で出るので重複させない。
  # --------------------------------------------------------------------------
  xdg.configFile."gtk-3.0/bookmarks" = {
    force = true;
    text = ''
      file:///mnt/WDDATA WDDATA
      file:///mnt/Local Local
      file:///mnt/WDDATA/Download Download
      file:///mnt/WDDATA/Picture Picture
    '';
  };

  # KDE 系アプリのカーソル。XCURSOR_THEME が効かない経路があるため明示する。
  # (kcm_cursor の「適用」と同じ場所)
  xdg.configFile."kcminputrc" = {
    force = true;
    text = ''
      [Mouse]
      cursorTheme=nanahira
      cursorSize=24
    '';
  };

  # --------------------------------------------------------------------------
  # 既定のアプリケーション
  #
  # Dolphin は KWallet 経由で SMB のパスワードを扱うが、この環境では
  # "Communication with the local password server failed" になるため
  # Thunar (gvfs 経由) を既定にする。
  #
  # ブラウザは floorp。以前 ~/.config/mimeapps.list に手で入っていた
  # 内容をそのまま Home Manager 管理に移した (放置すると activation が
  # "Existing file would be clobbered" で失敗する)。
  # --------------------------------------------------------------------------
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "inode/directory" = [ "thunar.desktop" ];
      "x-scheme-handler/discord" = [ "vesktop.desktop" ];
      "x-scheme-handler/http" = [ "floorp.desktop" ];
      "x-scheme-handler/https" = [ "floorp.desktop" ];
      "x-scheme-handler/chrome" = [ "floorp.desktop" ];
      "text/html" = [ "floorp.desktop" ];
      "application/x-extension-htm" = [ "floorp.desktop" ];
      "application/x-extension-html" = [ "floorp.desktop" ];
      "application/x-extension-shtml" = [ "floorp.desktop" ];
      "application/xhtml+xml" = [ "floorp.desktop" ];
      "application/x-extension-xhtml" = [ "floorp.desktop" ];
      "application/x-extension-xht" = [ "floorp.desktop" ];

      # アーカイブ。thunar-archive-plugin には
      # file-roller / ark / engrampa 用の .tap が同梱されているが、
      # xarchiver 用の .tap は入っていない。だから file-roller を既定にする。
      # (xarchiver は「アプリで開く」から手動で選べる)
      "application/zip" = [ "org.gnome.FileRoller.desktop" ];
      "application/x-zip-compressed" = [ "org.gnome.FileRoller.desktop" ];
      "application/x-7z-compressed" = [ "org.gnome.FileRoller.desktop" ];
      "application/x-rar" = [ "org.gnome.FileRoller.desktop" ];
      "application/x-rar-compressed" = [ "org.gnome.FileRoller.desktop" ];
      "application/x-tar" = [ "org.gnome.FileRoller.desktop" ];
      "application/gzip" = [ "org.gnome.FileRoller.desktop" ];
      "application/x-gzip" = [ "org.gnome.FileRoller.desktop" ];
      "application/x-bzip2" = [ "org.gnome.FileRoller.desktop" ];
      "application/x-xz" = [ "org.gnome.FileRoller.desktop" ];
      "application/x-compressed-tar" = [ "org.gnome.FileRoller.desktop" ];
      "application/x-bzip-compressed-tar" = [ "org.gnome.FileRoller.desktop" ];
      "application/x-xz-compressed-tar" = [ "org.gnome.FileRoller.desktop" ];
    };
  };

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;
}
