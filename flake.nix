{
  description = "My NixOS Server Configuration for a Raspberry Pi 5";

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-unstable";
    nixos-hardware = {
      url = "nixos-hardware/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # vencloud.url = "path:./pkgs/vencloud";
    # vencloud.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { nixpkgs, disko, nixos-hardware, ... }: {
    nixosConfigurations = {
      pix = nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        modules = [
          ./configuration.nix
          nixos-hardware.nixosModules.raspberry-pi-5

          disko.nixosModules.disko
          (import ./disko-config.nix)
        ];
      };
      pix-x86 = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [
          ./hardware-configuration.nix
          ./configuration.nix
          disko.nixosModules.disko
          (import ./disko-config.nix {
            device = "/dev/vda";
            bootMount = "/boot/EFI";
          })

          ({ pkgs, ... }: {
            # Use the systemd-boot EFI boot loader.
            boot.loader = {
              efi = {
                # canTouchEfiVariables = true;
                efiSysMountPoint = "/boot/EFI";
              };
              systemd-boot = {
                enable = true;
                editor = false;
              };
              grub.enable = false;
              timeout = 2;
            };

            # Use latest kernel.
            boot.kernelPackages = pkgs.linuxPackages_latest;
          })
        ];
      };
    };
  };
}
