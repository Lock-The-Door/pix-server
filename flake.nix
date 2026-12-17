{
  description = "My NixOS Server Configuration for a Raspberry Pi 5";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-26.05/nixexprs.tar.zst";
    nixos-raspberrypi.url = "github:nvmd/nixos-raspberrypi/main";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";

    # vencloud.url = "path:./pkgs/vencloud";
    # vencloud.inputs.nixpkgs.follows = "nixpkgs";
  };

  nixConfig = {
    extra-substituters = [ "https://nixos-raspberrypi.cachix.org" ];
    extra-trusted-public-keys = [
      "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
    ];
  };

  outputs =
    {
      nixpkgs,
      nixos-raspberrypi,
      disko,
      ...
    }:
    {
      nixosConfigurations = {
        pix = nixos-raspberrypi.lib.nixosSystemFull {
          modules = [
            (import ./boot/rpi.nix { inherit nixos-raspberrypi; })
            ./configuration.nix
            disko.nixosModules.disko
            (import ./disko-config.nix { inherit nixpkgs; })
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
