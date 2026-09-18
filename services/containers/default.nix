{
	imports = [
		../nix-utils/container-service.nix
	];

	services.containerServices = {
		"wakapi" = {
			id = 2;
			portMapping = [
				{
					servicePort = 3000;
					hostPort = 3000;
				}
			];
			dataMountPoint = "/var/lib/private/wakapi";
			containerConfig = import ./wakapi.nix;
		};


	};
}
