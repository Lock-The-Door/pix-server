{ ... }: {
  imports = [ ./pix-services.nix ];

  pixServices.services.vencloud = {

    config = { ... }: {
      imports = [ ../pkgs/vencloud ];

      services.vencloud = {
        enable = true;
        allowedUsers = [ 374284798820352000 ];
        proxyHeader = "X-Forwarded-For";
        environmentFiles = [ "/run/pix-service/secrets/vencloud.env" ];
      };

      services.redis.servers."" = {
        enable = true;
        save = [
          [
            300
            1
          ]
          [
            60
            10
          ]
        ];
        unixSocket = null;
      };

      system.stateVersion = "25.11";
    };

    enableSecrets = true;
    dataDirs = [ "/var/lib/redis" ];

    portMappings = [
      {
        to = 8080;
      }
    ];

    networking = {
      enable = true;
      tcpProxyEnable = true;
      proxyType = "proxy";
      targets = [ "discord.com" ];
    };
  };
}
