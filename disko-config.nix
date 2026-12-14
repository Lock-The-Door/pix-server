{
  disko.devices = {
    disk = {
      pix-server = {
        imageSize = "16G";
        type = "disk";
        device = "/dev/mmcblk0";
        content = {
          type = "gpt";
          partitions = {
            bootloader = {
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
            boot = {
              priority = 2;
              start = "0";
              end = "+512M";
              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/boot";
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
                    mountOptions = [
                      "compress=zstd"
                      "noatime"
                    ];
                    mountpoint = "/";
                  };
                  "/nix" = {
                    mountOptions = [
                      "compress=zstd"
                      "noatime"
                    ];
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
                    mountOptions = [
                      "compress=zstd"
                      "noatime"
                    ];
                    swap = {
                      swapfile.size = "8G";
                    };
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
