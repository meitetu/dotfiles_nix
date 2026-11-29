{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{

  imports = [
    ./hardware-configuration.nix
    inputs.sonora.nixosModules.default
    ../../pkgs/dartctl
  ];

  # --------------------------------------------------------------------------
  # Boot
  # --------------------------------------------------------------------------
  boot.loader = {
    systemd-boot.enable = true;
    efi.canTouchEfiVariables = true;
  };

  # --------------------------------------------------------------------------
  # CachyOS カーネル
  #
  # nixpkgs の linuxPackages の代わりに CachyOS のパッチ + チューニングを
  # 当てたカーネルを使う。
  #
  # - overlays.pinned: この flake がビルド時に使った nixpkgs と一致するので
  #   バイナリキャッシュ (cache.lantian.pub) が効く。
  # - x86_64-v3: AVX2 世代以降向けの最適化ビルド。
  #   i7-10700 (Comet Lake) は AVX2 対応なので v3 が使える。
  #   もし起動しなくなったら `linux-cachyos-latest` (汎用) に戻す。
  # --------------------------------------------------------------------------
  nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.pinned ];

  boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest-x86_64-v3;

  # --------------------------------------------------------------------------
  # Filesystems
  # `./hardware-configuration.nix` (nixos-generate-config の出力) を使用する。
  # --------------------------------------------------------------------------

  # --------------------------------------------------------------------------
  # 追加ディスク (自動マウント)
  #
  # /mnt/WDDATA : WD 1TB HDD (/dev/sda1, NTFS, label WDDATA)
  # /mnt/Local  : KIOXIA SSD  (/dev/sdb3, NTFS, label Local)
  #
  # 内蔵ディスクなので起動時にマウントする。`nofail` を付けているので、
  # パーティションが未作成・故障などでも起動は止まらない。
  # マウントポイントは tmpfiles で作成する。
  #
  # ntfs-3g を使う理由:
  #   ntfs3 (カーネルドライバ) は NTFS のセキュリティ記述子を尊重するため、
  #   ボリュームのルートが Windows 側で Administrators 所有だと、uid= を
  #   指定しても一般ユーザーでは書き込めない (ルート直下に新規作成できない)。
  #   ntfs-3g は uid/gid/umask を素直に適用する。
  # --------------------------------------------------------------------------
  fileSystems."/mnt/WDDATA" = {
    device = "/dev/disk/by-label/WDDATA";
    fsType = "ntfs-3g";
    options = [
      "rw"
      "uid=1000"
      "gid=100"
      "umask=0002"
      "nofail"
      "x-systemd.device-timeout=10s"
    ];
  };

  fileSystems."/mnt/Local" = {
    device = "/dev/disk/by-label/Local";
    fsType = "ntfs-3g";
    options = [
      "rw"
      "uid=1000"
      "gid=100"
      "umask=0002"
      "nofail"
      "x-systemd.device-timeout=10s"
    ];
  };

  systemd.tmpfiles.rules = [
    "d /mnt 0755 root root -"
    "d /mnt/WDDATA 0755 root root -"
    "d /mnt/Local 0755 root root -"
  ];

  # --------------------------------------------------------------------------
  # Display manager / session
  #
  # GDM は保存済みセッションが無い場合、全セッションディレクトリを
  # アルファベット順に列挙して最初の .desktop を選ぶ (NoDisplay も考慮しない)。
  # そのため GDM 自身の greeter 用ディレクトリにある gnome-greeter.desktop
  # (Exec=gnome-session --session gnome-login) が選ばれてしまい、
  # PATH に gnome-session が無いため spawn に失敗して
  # 「Unable to run session」→「Session never registered」で GDM に戻る。
  #
  # 1. defaultSession を設定すると preStart の set-session が
  #    AccountsService の Session を hyprland に書き、GDM がそれを読む。
  # 2. 念のため GDM 自身のフォールバックセッションも hyprland にする。
  # --------------------------------------------------------------------------
  services.displayManager.defaultSession = "hyprland";

  services.displayManager.gdm.settings.daemon.FallbackSession = "hyprland";

  # 検証用: ログイン確認後に削除する
  services.displayManager.gdm.debug = true;

  # GDM デーモン (greeter を起動する側) の PATH。
  # /etc/pam/environment の PATH がユーザーセッションには効くが、
  # デーモン側にもシステムプロファイルを持たせておく。
  systemd.services.display-manager.environment.PATH = lib.mkForce (
    "/run/wrappers/bin:"
    + "/run/current-system/sw/bin:"
    + "/etc/profiles/per-user/meitetu/bin:"
    + "/home/meitetu/.nix-profile/bin:"
    + "${pkgs.gnome-session}/bin"
  );

  # --------------------------------------------------------------------------
  # Networking
  # --------------------------------------------------------------------------
  networking.hostName = "akari";

  # --------------------------------------------------------------------------
  # Locale / timezone
  # --------------------------------------------------------------------------
  time.timeZone = "Asia/Tokyo";

  i18n.defaultLocale = "ja_JP.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "ja_JP.UTF-8";
    LC_MEASUREMENT = "ja_JP.UTF-8";
    LC_MONETARY = "ja_JP.UTF-8";
    LC_NAME = "ja_JP.UTF-8";
    LC_NUMERIC = "ja_JP.UTF-8";
    LC_PAPER = "ja_JP.UTF-8";
    LC_TELEPHONE = "ja_JP.UTF-8";
    LC_TIME = "ja_JP.UTF-8";
  };

  # --------------------------------------------------------------------------
  # Users
  # --------------------------------------------------------------------------
  users.users.meitetu = {
    isNormalUser = true;
    description = "meitetu";
    extraGroups = [ "networkmanager" "wheel" "video" "render" "input" "audio" ];
    shell = pkgs.zsh;
  };

  # --------------------------------------------------------------------------
  # Nix
  # --------------------------------------------------------------------------
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;

    # CachyOS カーネルのバイナリキャッシュ (xddxdd/nix-cachyos-kernel)。
    # これが無いとカーネルを毎回フルビルドすることになる。
    # cache.nixos.org は NixOS が mkAfter で自動追加するのでここには書かない
    # (書くと重複する)。
    # CachyOS カーネルと Sonora のバイナリキャッシュ。
    # これが無いと毎回ソースビルドになる (カーネル30分 / Sonora 1447 derivations)。
    # sweet-ime も fcitx5 アドオンを毎回 Rust からビルドしないように追加する。
    # cache.nixos.org は NixOS が mkAfter で自動追加するのでここには書かない。
    substituters = [
      "https://cache.lantian.pub/lantian"
      "https://sonora.cachix.org"
      "https://sweet-ime.cachix.org"
    ];
    trusted-public-keys = [
      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
      "sonora.cachix.org-1:qbPeDsvZPbwUWHpQS5Oe0bjz5oHAVscHem+MCzwrc9Q="
      "sweet-ime.cachix.org-1:KrnImhtgcdSD1qlYusdBprFJWl/AsgL24H+QUwDZbIY="
    ];
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  # --------------------------------------------------------------------------
  # Fonts (CJK + emoji)
  # --------------------------------------------------------------------------
  fonts.fontDir.enable = true;

  # --------------------------------------------------------------------------
  # Hardware acceleration
  # --------------------------------------------------------------------------
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  # AMD GPU
  hardware.amdgpu.initrd.enable = lib.mkDefault true;

  # --------------------------------------------------------------------------
  # Akari desktop
  # --------------------------------------------------------------------------
  programs.akari = {
    enable = true;
    # 自分の壁紙に置き換えてください:
    # wallpaper = ../../assets/wallpaper.jpg;
    everydayApps = true;
    faceAuth = true;
    gaming = true;
    vr = true;
  };

  # --------------------------------------------------------------------------
  # Sonora (音楽ストリーミングクライアント)
  # --------------------------------------------------------------------------
  programs.sonora.enable = true;

  # --------------------------------------------------------------------------
  # HyperX Pulsefire Dart (公式ソフトは Windows 専用)
  # 実装は pkgs/dartctl。ライティング・DPI・ボタン・ポーリングレート。
  # ベンダ HID (usage page 0xFF00) は uaccess だけでは権限が付かないため
  # udev ルール (GROUP/MODE) もモジュール側で入れている。
  # --------------------------------------------------------------------------
  programs.dartctl.enable = true;

  # --------------------------------------------------------------------------
  # Misc
  # --------------------------------------------------------------------------
  # SSH。パスワード認証で受け付ける。root の直接ログインは禁止し、
  # meitetu で入って sudo を使う。
  # 外部から開ける場合は鍵認証 + ポート変更を検討すること。
  #
  # 注意: opentunnel.xyz (opencode のリモート) は外向き接続なので
  # ファイアウォールの input ルールとは無関係。閉じても影響しない。
  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  system.stateVersion = "25.11";
}
