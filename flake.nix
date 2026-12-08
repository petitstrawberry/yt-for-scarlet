{
  description = "YouTube client for Scarlet";

  nixConfig = {
    extra-substituters = [ "https://scarlet-rust-toolchain.cachix.org" ];
    extra-trusted-public-keys = [
      "scarlet-rust-toolchain.cachix.org-1:p+coBExi0nNTIvWF/oM9H9/1/GhwFtqGZ2Vs+4pYl6o="
    ];
  };

  inputs = {
    # The Scarlet toolchain and its Cargo builder.
    scarlet-rust-nix.url = "github:petitstrawberry/scarlet-rust-nix/4fc8f51c28700bcdf99d3e6a9df8efe7345ccef7";
    # The toolchain's own package set, so its cached builds are reused.
    nixpkgs.follows = "scarlet-rust-nix/nixpkgs";
  };

  outputs =
    { nixpkgs, scarlet-rust-nix, ... }:
    let
      lib = nixpkgs.lib;
      systems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
    in
    {
      # Scarlet artifacts, for Scarlet images to compose:
      #
      #   scarlet-aarch64  bin/yt and bin/yt-gui
      #   scarlet-riscv64  bin/yt and bin/yt-gui
      packages = lib.genAttrs systems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          src = lib.fileset.toSource {
            root = ./.;
            fileset = lib.fileset.unions [
              ./.cargo
              ./Cargo.toml
              ./Cargo.lock
              ./LICENSE
              ./scarlet-youtube
              ./scarlet-youtube-net
              ./vendor
              ./yt
              ./yt-gui
            ];
          };
          scarlet =
            arch: target: gcc:
            scarlet-rust-nix.lib.buildRustPackage {
              inherit pkgs src target;
              name = "yt-scarlet-${arch}";
              cargoHash = "sha256-vV/21AmrjHZD3bSRm1twLl+mSKz3l8KoHURzwVxzL6Q=";
              bins = [
                "yt"
                "yt-gui"
              ];
              # .cargo/config.toml compiles C dependencies with this cross GCC.
              nativeBuildInputs = [ gcc ];
              # Outside Linux the builder compiles in /private/tmp, and the GCC
              # wrapper would otherwise drop include paths outside the build
              # directory, such as ring's.
              env.NIX_ENFORCE_PURITY = "0";
              postInstall = ''
                install -Dm644 ${src}/LICENSE $out/share/licenses/yt/LICENSE
              '';
            };
        in
        {
          scarlet-aarch64 =
            scarlet "aarch64" "aarch64-unknown-scarlet"
              pkgs.pkgsCross.aarch64-multiplatform.buildPackages.gcc;
          scarlet-riscv64 =
            scarlet "riscv64" "riscv64gc-unknown-scarlet"
              pkgs.pkgsCross.riscv64.buildPackages.gcc;
        }
      );
    };
}
