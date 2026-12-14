{ pkgs, lib, ... }: {
  # hardware.enableRedistributableFirmware = true;
  hardware.raspberry-pi.firmware = {
    enable = true;
    uboot.enable = true;
  };
  boot = {
    initrd.systemd.tpm2.enable = lib.mkForce false;
    kernelParams = [ "console=tty0" ];
  };

  environment.systemPackages = with pkgs; [ raspberrypi-eeprom ];
}
