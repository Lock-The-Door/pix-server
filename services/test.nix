{ ... }: {
  imports = [ ./pix-services.nix ];

  pixServices.services.test = {
    enable = true;
    config = { ... }: {
      services.caddy = {
        enable = true;
        globalConfig = ''
          auto_https off
        '';
        extraConfig = ''
          :80 {
            bind fd/3
            respond "Hello from Caddy test service!" 200
          }
        '';
      };

      systemd.sockets.caddy = {
        wantedBy = [ "sockets.target" ];
        socketConfig = {
          ListenStream = "/run/pix-service/sockets/test.socket";
          SocketMode = "0600";
        };
      };

      systemd.services.caddy = {
        requires = [ "caddy.socket" ];
        after = [ "caddy.socket" ];
      };

      system.stateVersion = "26.05";
    };
    portMappings = [
      {
        to = "test.socket";
      }
    ];
  };
}
