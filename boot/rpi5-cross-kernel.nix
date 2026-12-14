{ nixpkgs, nixos-hardware }:
let
  pkgsCross = import nixpkgs {
    localSystem = "x86_64-linux";
    crossSystem = "aarch64-linux";

    overlays = [
      (final: prev: {
        ccacheWrapper = prev.ccacheWrapper.override {
          extraConfig = ''
            export CCACHE_COMPRESS=1
            export CCACHE_DIR="/nix/var/cache/ccache"
            export CCACHE_UMASK=007
            export CCACHE_SLOPPINESS=random_seed
            export CCACHE_MAXSIZE="10G"
            if [ ! -d "$CCACHE_DIR" ]; then
              echo "Directory '$CCACHE_DIR' does not exist"
              exit 1
            fi
            if [ ! -w "$CCACHE_DIR" ]; then
              echo "Directory '$CCACHE_DIR' is not accessible for user $(whoami)"
              exit 1
            fi
          '';
        };
      })
    ];
  };

  rpi5Kernel =
    (pkgsCross.callPackage "${nixos-hardware}/raspberry-pi/common/kernel.nix" {
      rpiVersion = 5;
    }).override
      {
        stdenv = pkgsCross.ccacheStdenv;
      };
in
# Returned NixOS module
{ lib, ... }:
{
  boot.kernelPackages = lib.mkForce (pkgsCross.linuxPackagesFor rpi5Kernel);
  nix.settings = {
    extra-substituters = [ "http://nix-cache.iusearchbtw:5080" ];
    extra-trusted-public-keys = [
      "nix-cache.iusearchbtw-05:gNVsGOiMNO3S9PeGegtOJtgL23ocUt4/JFQBLUvtxtI="
    ];
  };
}
