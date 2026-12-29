{ ... }: {
  imports = [ ./pix-services.nix ];

  pixServices.services.wakapi = {
    config = { ... }: {
      services.wakapi = {
        enable = true;
        environmentFiles = [ "/run/pix-service/secrets/password_pepper.env" ];
        settings = {
          server = {
            public_url = "https://wakapi.pug-squeaker.ts.net";
          };
          app = { leaderboard_enabled = false; };
          security = {
            allow_signup = false;
            disable_frontpage = true;
            insecure_cookies = false;
            trust_reverse_proxy_ips = "127.0.0.1";
          };
          db = {
            name = "/var/lib/wakapi/wakapi.db";
            dialect = "sqlite3";
          };
        };
      };

      system.stateVersion = "25.11";
    };

    enableSecrets = true;
    dataDirs = [ "/var/lib/private/wakapi" ];

    portMappings = [
      {
        to = 3000;
      }
    ];

    networking = {
      enable = true;
      tcpProxyEnable = true;
      proxyType = "proxy";
      targets = [
        "wakatime.com"
        "*.wakatime.com"
      ];
    };
  };
}
