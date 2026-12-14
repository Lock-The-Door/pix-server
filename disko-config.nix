{ nixpkgs }: {
  nixpkgs.hostPlatform = "aarch64-linux";

  disko.imageBuilder = {
    enableBinfmt = true;
    pkgs = nixpkgs.legacyPackages.x86_64-linux;
    kernelPackages = nixpkgs.legacyPackages.x86_64-linux.linuxPackages_latest;
  };
  disko.devices = {
    disk = {
      pix-server = {
        imageSize = "14G";
        type = "disk";
        device = "/dev/mmcblk0";
        content = {
          type = "gpt";
          partitions = {
            boot = {
              priority = 1;
              start = "1M";
              end = "512M";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot/firmware";
                mountOptions = [ "umask=0077" ];
              };
            };
            root = {
              size = "100%";
              content = {
                type = "btrfs";
                extraArgs = [ "-f" ]; # Override existing partition
                # Subvolumes must set a mountpoint in order to be mounted,
                # unless their parent is mounted
                subvolumes = {
                  # System mounts
                  "/rootfs" = {
                    mountOptions = [ "compress=zstd" "noatime" ];
                    mountpoint = "/";
                  };
                  "/nix" = {
                    mountOptions = [ "compress=zstd" "noatime" ];
                    mountpoint = "/nix";
                  };
                  # OS config mount
                  "/nixos" = {
                    mountOptions = [ "compress=zstd" ];
                    mountpoint = "/etc/nixos";
                  };
                  # Data mounts
                  "/home" = {
                    mountOptions = [ "compress=zstd" ];
                    mountpoint = "/home";
                  };
                  "/data" = {
                    mountOptions = [ "compress=zstd" ];
                    mountpoint = "/data";
                  };
                  # Subvolume for the swapfile
                  "/swap" = {
                    mountpoint = "/.swap";
                    mountOptions = [ "compress=zstd" "noatime" ];
                    swap = { swapfile.size = "8G"; };
                  };
                };
              };
            };
          };
        };
      };
    };
  };
}
