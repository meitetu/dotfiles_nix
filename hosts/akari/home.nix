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
    wallpaper = "/mnt/WDDATA/Picture/149545359_p0.jpg";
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
    download = "/mnt/WDDATA/Download";
    pictures = "/mnt/WDDATA/Picture";
    desktop = "${config.home.homeDirectory}/Desktop";
    documents = "${config.home.homeDirectory}/Documents";
    music = "${config.home.homeDirectory}/Music";
    videos = "${config.home.homeDirectory}/Videos";
    templates = "${config.home.homeDirectory}/Templates";
    publicShare = "${config.home.homeDirectory}/Public";
  };

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;
}
