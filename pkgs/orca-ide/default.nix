{ lib, stdenv, fetchurl, dpkg, makeWrapper, autoPatchelfHook, alsa-lib, at-spi2-atk
, at-spi2-core, cairo, cups, dbus, expat, glib, gtk3, libdrm, libgbm, libGL
, libnotify, libpulseaudio, libxkbcommon, nspr, nss, pango, systemd, pipewire
, libva, vulkan-loader, libx11, libxcomposite, libxdamage, libxext, libxfixes
, libxrandr, libxcb, ... }:

# Orca IDE (https://orca.dev) — エージェント型 IDE (ADE)。
#
# nixpkgs にパッケージが無く、上流も flake を提供していないため
# 公式の .deb を展開して包む。Electron のバイナリを同梱しているので
# electron パッケージへの差し替えは不要。
#
# アップデート手順:
#   1. https://github.com/stablyai/orca/releases で最新版を確認
#   2. version を更新し、hash を次で取得する:
#      nix-prefetch-url --type sha256 \
#        https://github.com/stablyai/orca/releases/download/vX.Y.Z/orca-ide_X.Y.Z_amd64.deb
#   3. 変換して hash に貼る:
#      nix hash convert --hash-algo sha256 --to sri <上で出た hash>
stdenv.mkDerivation (finalAttrs: {
  pname = "orca-ide";
  version = "1.4.278";

  src = fetchurl {
    url = "https://github.com/stablyai/orca/releases/download/v${finalAttrs.version}/orca-ide_${finalAttrs.version}_amd64.deb";
    hash = "sha256-0lA+DPzzKg3ckopclD6n3G18L950m1m6GHGfegAfuE8=";
  };

  nativeBuildInputs = [
    dpkg
    makeWrapper
    autoPatchelfHook
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libdrm
    libgbm
    libGL
    libnotify
    libpulseaudio
    libxkbcommon
    nspr
    nss
    pango
    systemd
    libx11
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxrandr
    libxcb
    # 画面共有 / 音声まわり
    pipewire
    libva
    vulkan-loader
  ];

  # .deb は data.tar.* を含むので dpkg-deb で展開する。
  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x ${finalAttrs.src} .
    runHook postUnpack
  '';

  # Electron が同梱する .so は壊さない。
  # 実行ファイルだけ patchelf の対象にする。
  dontAutoPatchelf = false;
  autoPatchelfIgnoreMissingDeps = [
    # 同梱の libffmpeg.so が要求するが、NixOS では差し替え不要
    "libffmpeg.so"
    # .deb には musl 向けのビルドも同梱されている (orcad-template 用)。
    # glibc 環境では使わないので無視する。
    "libc.musl-x86_64.so.1"
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt $out/bin
    cp -r opt/Orca $out/opt/Orca

    # Electron は標準出力に出すと落ちるのでラッパー経由で起動する。
    makeWrapper $out/opt/Orca/orca-ide $out/bin/orca-ide \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [
        alsa-lib
        at-spi2-atk
        at-spi2-core
        cairo
        cups
        dbus
        expat
        glib
        gtk3
        libdrm
        libgbm
        libGL
        libnotify
        libpulseaudio
        libxkbcommon
        nspr
        nss
        pango
        systemd
        libx11
        libxcomposite
        libxdamage
        libxext
        libxfixes
        libxrandr
        libxcb
        pipewire
        libva
        vulkan-loader
      ]} \
      --set-default ELECTRON_OZONE_PLATFORM_HINT auto \
      --add-flags "--enable-wayland-ime=true" \
      --add-flags "--ozone-platform-hint=auto" \
      --add-flags "--enable-features=WaylandWindowDecorations,WaylandIME"

    # .desktop は Exec が /opt/Orca/orca-ide 固定なので書き換える
    install -Dm444 usr/share/applications/orca-ide.desktop \
      $out/share/applications/orca-ide.desktop
    substituteInPlace $out/share/applications/orca-ide.desktop \
      --replace-fail 'Exec=/opt/Orca/orca-ide' 'Exec=orca-ide'

    for size in 24 32 64 128 256 512; do
      src="usr/share/icons/hicolor/''${size}x''${size}/apps/orca-ide.png"
      if [ -f "$src" ]; then
        install -Dm444 "$src" "$out/share/icons/hicolor/''${size}x''${size}/apps/orca-ide.png"
      fi
    done

    runHook postInstall
  '';

  meta = {
    description = "Agent development environment for running coding agents in parallel";
    homepage = "https://orca.dev";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "orca-ide";
  };
})
