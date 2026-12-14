{ nixos-raspberrypi }:
{ pkgs, ... }: {
  # Hardware specific configuration
  imports = with nixos-raspberrypi.nixosModules; [
    raspberry-pi-5.base
    usb-gadget-ethernet
    raspberry-pi-5.wireless
    raspberry-pi-5.bluetooth
  ];
  boot.loader.raspberry-pi.bootloader = "kernel";

  environment.systemPackages = with pkgs; [ raspberrypi-eeprom ];
}
