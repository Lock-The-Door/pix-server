{ ... }: {
  imports = [
    ./pix-services.nix
  ];

  pixServices.services.joplin-server = {
    config = { ... }: {
      imports = [
        ../pkgs/joplin-server/module.nix
      ];

      services.joplin-server = {
        enable = true;
        baseUrl = "https://joplin-server.pug-squeaker.ts.net";
        settings = {
          MAX_TIME_DRIFT = 0;
        };
      };

      nixpkgs.config.allowUnfree = true;
      system.stateVersion = "26.05";
    };

    dataDirs = [ "/var/lib/postgresql" ];

    portMappings = [
      {
        from = {
          protocol = "tls-terminated-tcp";
          port = 443;
        };
        to = 22300;
      }
    ];
  };
}
