{ ... }: {
  imports = [ ./pix-services.nix ];

  pixServices.services.test = {
    enable = true;
    # systemdSockets = [ "caddy" ];
    config = { ... }: {
      services.caddy = {
        enable = true;
        globalConfig = ''
          auto_https off
        '';
        extraConfig = ''
          :80 {
            # bind fd/3
            respond "Hello from Caddy test service!" 200
          }
        '';
      };

      system.stateVersion = "26.05";
    };
    dataDirs = [ ];
    portMappings = [
      {
        # to = "caddy.socket";
        to = 80;
      }
    ];
  };
}
