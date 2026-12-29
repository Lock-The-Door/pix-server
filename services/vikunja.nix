{ ... }: {
  imports = [ ./pix-services.nix ];

  pixServices.services.vikunja = {
    config = { ... }: {
      services.vikunja = {
        enable = true;
        frontendScheme = "https";
        frontendHostname = "vikunja.pug-squeaker.ts.net";
      };

      system.stateVersion = "25.11";
    };

    dataDirs = [ "/var/lib/private/vikunja" ];

    portMappings = [
      {
        to = 3456;
      }
    ];
  };
}
