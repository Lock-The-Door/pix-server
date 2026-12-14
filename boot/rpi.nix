{ pkgs, ... }: {
	hardware.enableRedistributableFirmware = true;
	hardware.raspberry-pi.firmware = {
		enable = true;
		uboot.enable = true;
	};

	environment.systemPackages = with pkgs; [ raspberrypi-eeprom ];
}
