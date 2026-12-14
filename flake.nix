{
  description = "My NixOS Server Configuration for a Raspberry Pi 5";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-26.05/nixexprs.tar.zst";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    nixos-raspberrypi.url = "github:nvmd/nixos-raspberrypi/main";

    # vencloud.url = "path:./pkgs/vencloud";
    # vencloud.inputs.nixpkgs.follows = "nixpkgs";
  };

  nixConfig = {
    extra-substituters = [
      "https://nixos-raspberrypi.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
    ];
  };

  outputs =
    {
      nixpkgs,
      disko,
      nixos-raspberrypi,
      ...
    }:
    {
      nixosConfigurations = {
        pix = nixos-raspberrypi.lib.nixosSystemFull {
          modules = [
            {
              # Hardware specific configuration
              imports = with nixos-raspberrypi.nixosModules; [
                raspberry-pi-5.base
                usb-gadget-ethernet
                raspberry-pi-5.wireless
                raspberry-pi-5.bluetooth
              ];
              boot.loader.raspberry-pi.bootloader = "kernel";
            }
            ./configuration.nix
            disko.nixosModules.disko
            ./disko-config.nix
            (
              { ... }:
              {
                nixpkgs.hostPlatform = "aarch64-linux";

                disko.imageBuilder = {
                  enableBinfmt = true;
                  pkgs = nixpkgs.legacyPackages.x86_64-linux;
                  kernelPackages = nixpkgs.legacyPackages.x86_64-linux.linuxPackages_latest;
                };
              }
            )
          ];
        };
        pix-x86 = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          modules = [
            ./hardware-configuration.nix
            ./configuration.nix
            disko.nixosModules.disko
            ./disko-config-efi.nix
            ./boot/x86.nix
          ];
        };
      };
    };
}
