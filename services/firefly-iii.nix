let
  fireflyUrl = "https://firefly-iii.pug-squeaker.ts.net";
in
{ ... }: {
  imports = [ ./pix-services.nix ];

  pixServices.services.firefly-iii = {
    config = { config, pkgs, ... }: {
      i18n.defaultLocale = "en_CA.UTF-8";
      i18n.extraLocales = [ "en_US.UTF-8/UTF-8" ];

      services.caddy = {
        enable = true;
        group = "firefly-iii";
        globalConfig = ''
          auto_https off
          servers {
            trusted_proxies_unix
          }
        '';
        extraConfig = ''
          :80 {
            bind fd/3 127.0.0.1
            encode

            @phpPath path_regexp phpPath ^/.+\.php(/?.*)$
            @static not path *.php

            handle_path /data-importer/* {
              root * ${pkgs.firefly-iii-data-importer}/public
              redir @phpPath /data-importer/{re.phpPath.1} 308

              php_fastcgi unix//run/phpfpm/firefly-iii-data-importer.sock {
                rewrite /index.php/{path}
                capture_stderr
                env REMOTE_ADDR {client_ip}
              }
              file_server @static
            }

            handle {
              root * ${pkgs.firefly-iii}/public
              redir @phpPath /{re.phpPath.1} 308

              php_fastcgi unix//run/phpfpm/firefly-iii.sock {
                rewrite /index.php/{path}
                capture_stderr
                env REMOTE_ADDR {client_ip}
              }
              file_server @static
            }
          }
        '';
      };

      services.firefly-iii = {
        enable = true;
        settings = {
          APP_ENV = "production";
          APP_URL = fireflyUrl;
          APP_KEY_FILE = "/run/credentials/firefly-iii-setup.service/app_key";
          TZ = "America/Toronto";
          COOKIE_SECURE = "true";
          ENABLE_EXTERNAL_MAP = "true";
          ENABLE_EXCHANGE_RATES = "true";
          ENABLE_EXTERNAL_RATES = "true";
          MAP_DEFAULT_LAT = "43.6425";
          MAP_DEFAULT_LONG = "-79.387222";
          MAP_DEFAULT_ZOOM = "6";
          VALID_URL_PROTOCOLS = "http, https, mailto";
          TRUSTED_PROXIES = "*";
        };
      };

      services.firefly-iii-data-importer = {
        enable = true;
        group = "firefly-iii";
        settings = {
          FIREFLY_III_URL = "http://127.0.0.1";
          VANITY_URL = fireflyUrl;
          APP_ENV = "production";
          TZ = "America/Toronto";
          TRUSTED_PROXIES = "*";
        };
      };

      services.phpfpm.pools.firefly-iii.phpEnv = config.networking.proxy.envVars;

      systemd.services.firefly-iii-setup.serviceConfig.LoadCredential = [
        "app_key:/run/pix-service/secrets/app_key"
      ];

      system.stateVersion = "25.11";
    };

    enableSecrets = true;
    dataDirs = [
      "/var/lib/firefly-iii/storage/database"
      "/var/lib/firefly-iii/storage/upload"
    ];

    systemdSockets = [ "caddy" ];

    portMappings = [
      {
        to = "caddy.socket";
      }
    ];

    networking = {
      enable = true;
      tcpProxyEnable = true;
      proxyType = "proxy";
      targets = [ "ff3exchangerates.z6.web.core.windows.net" ];
    };
  };
}
