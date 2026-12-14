{
  description = "My NixOS Server Configuration for a Raspberry Pi 5";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    nixos-hardware = {
      url = "nixos-hardware/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # vencloud.url = "path:./pkgs/vencloud";
    # vencloud.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      disko,
      nixos-hardware,
      ...
    }:
    {
      nixosModules.rpi5-cross-kernel = import ./boot/rpi5-cross-kernel.nix {
        inherit nixpkgs nixos-hardware;
      };

      nixosConfigurations = {
        pix = nixpkgs.lib.nixosSystem {
          system = "aarch64-linux";
          modules = [
            nixos-hardware.nixosModules.raspberry-pi-5
            self.nixosModules.rpi5-cross-kernel
            ./configuration.nix
            disko.nixosModules.disko
            ./disko-config.nix
            ./boot/rpi.nix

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
