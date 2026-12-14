{ pkgs, ... }: {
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
}
