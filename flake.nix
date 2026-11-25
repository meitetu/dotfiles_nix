{
  description = "meitetu dotfiles — NixOS + Home Manager (Akari theme, zsh, nvim)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Face authentication (nixpkgs has no `gaze` package)
    gaze = {
      url = "github:GunduLabs/gaze";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # CachyOS カーネル (nixpkgs には無い)
    # overlays.pinned を使うと、この flake がビルド時に使った nixpkgs と
    # 同じリビジョンになるためバイナリキャッシュが効く。
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

    # 音楽ストリーミングクライアント Sonora。
    # stable ブランチは cachix にビルド済みがあり、ソースビルドを避けられる。
    sonora.url = "github:sonorahq/sonora/stable";

    # Sweet IME (Rust 製の日本語入力, fcitx5 アドオン)。
    # nixpkgs を follows しないこと: sweet-ime は自分の flake に固定した
    # nixpkgs で CI ビルドしたものを https://sweet-ime.cachix.org に
    # 置いているので、follows すると derivation が変わってキャッシュが
    # 当たらなくなる (実際に follows すると評価エラーにもなった)。
    sweet-ime.url = "github:frost-1256/sweet-ime";
  };

  # カーネルのバイナリキャッシュ (Lantian の Attic)。
  # これが無いと毎回カーネルをフルビルドすることになる (30分以上)。
  nixConfig = {
    extra-substituters = [
      "https://cache.lantian.pub/lantian"
      "https://sonora.cachix.org"
      "https://sweet-ime.cachix.org"
    ];
    extra-trusted-public-keys = [
      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
      "sonora.cachix.org-1:qbPeDsvZPbwUWHpQS5Oe0bjz5oHAVscHem+MCzwrc9Q="
      "sweet-ime.cachix.org-1:KrnImhtgcdSD1qlYusdBprFJWl/AsgL24H+QUwDZbIY="
    ];
  };

  outputs = { self, nixpkgs, home-manager, gaze, nix-cachyos-kernel, sonora, ... }@inputs:
    let
      system = "x86_64-linux";
      lib = nixpkgs.lib;
      pkgs = nixpkgs.legacyPackages.${system};

      # Common arguments every module gets.
      specialArgs = { inherit inputs system; };
    in {
      # ----------------------------------------------------------------------
      # NixOS hosts
      # ----------------------------------------------------------------------
      nixosConfigurations = {
        akari = nixpkgs.lib.nixosSystem {
          inherit system specialArgs;
          modules = [
            ./hosts/akari
            ./modules/akari
            gaze.nixosModules.default
            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.extraSpecialArgs = specialArgs;
              home-manager.sharedModules = [
                ./modules/akari/home.nix
                ./modules/zsh
                ./modules/nvim
                ./modules/starship
              ];
              home-manager.users.meitetu = import ./hosts/akari/home.nix;
            }
          ];
        };
      };

      # ----------------------------------------------------------------------
      # Standalone Home Manager (non-NixOS or testing)
      # ----------------------------------------------------------------------
      homeConfigurations."meitetu" = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        extraSpecialArgs = specialArgs;
        modules = [
          ./modules/akari/home.nix
          ./modules/zsh
          ./modules/nvim
          ./modules/starship
          ./hosts/akari/home.nix
        ];
      };

      # ----------------------------------------------------------------------
      # Modules for reuse
      # ----------------------------------------------------------------------
      nixosModules = {
        akari = ./modules/akari;
      };

      homeModules = {
        akari = ./modules/akari/home.nix;
        zsh = ./modules/zsh;
        nvim = ./modules/nvim;
        starship = ./modules/starship;
      };

      # ----------------------------------------------------------------------
      # Formatter
      # ----------------------------------------------------------------------
      formatter.${system} = pkgs.nixfmt-rfc-style;
    };
}
