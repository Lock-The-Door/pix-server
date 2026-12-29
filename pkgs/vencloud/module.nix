{
  lib,
  pkgs,
  config,
  ...
}:
let
  inherit (lib)
    mkOption
    mkIf
    types
    mkEnableOption
    mkPackageOption
    concatStringsSep
    ;
  cfg = config.services.vencloud;

  vencloudPkgs = {
    vencloud = pkgs.callPackage ./package.nix { };
  };
in
{
  options.services.vencloud = {
    enable = mkEnableOption "vencloud";
    package = mkPackageOption vencloudPkgs "vencloud" {
      pkgsText = "vencloudPkgs";
    };
    redisService = mkOption {
      type = types.str;
      default = "redis.service";
      description = "The name of the systemd redis service vencloud should depend on";
    };

    settings = mkOption {
      type = types.attrsOf types.str;
      default = { };
      description = "Settings for the Vencloud server. Refer to <https://github.com/Vencord/Vencloud/blob/main/.env.example>.";
    };

    host = mkOption {
      type = types.str;
      default = "0.0.0.0";
      description = "Host to bind the server to.";
    };
    port = mkOption {
      type = types.int;
      default = 8080;
      description = "Port to bind the server to.";
    };
    redisUri = mkOption {
      type = types.str;
      default = "127.0.0.1:6379";
      description = "The URI used for connecting to redis";
    };

    rootRedirect = mkOption {
      type = types.str;
      default = "https://github.com/Vencord/Vencloud";
      description = ''
        URL that the root of the API will redirect to.
                      The site specified here HAS TO link to the source code (including your modificiations, if applicable),
                      to comply with the AGPL-3.0 license terms.
                      If your instance is public, you should also provide a Privacy Policy for your users.'';
    };

    sizeLimit = mkOption {
      type = types.int;
      default = 32000000;
      description = "The maximum settings backup size in bytes. Default is 32MB.";
    };
    allowedUsers = mkOption {
      type = types.listOf types.int;
      default = [ ];
      description = "List of Discord user IDs allowed to use the service, separated by commas. If empty all users are allowed.";
    };
    prometheus = mkOption {
      type = types.bool;
      default = false;
      description = "Whether to enable and expose analytics at /metrics";
    };
    proxyHeader = mkOption {
      type = types.str;
      default = "";
      description = ''
        The header containing the connecting user's ip when running behind a reverse proxy,
                      e.g. X-Forwarded-For or CF-Connecting-IP. Used for anti abuse purposes.
                      If not using a reverse proxy, leave this empty'';
    };

    environmentFiles = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      example = "/run/secrets/vencloud.env";
      description = "Files to load environment variables from. Loaded variables override the nix configuration values. Include discord and pepper variables here.";
    };
  };

  config = mkIf cfg.enable {
    services.vencloud.settings = {
      HOST = cfg.host;
      PORT = toString cfg.port;
      REDIS_URI = cfg.redisUri;
      ROOT_REDIRECT = cfg.rootRedirect;
      SIZE_LIMIT = toString cfg.sizeLimit;
      ALLOWED_USERS = concatStringsSep "," (map toString cfg.allowedUsers);
      PROMETHEUS = toString cfg.prometheus;
      PROXY_HEADER = cfg.proxyHeader;
      HTTPS_PROXY = config.networking.proxy.httpsProxy;
    };

    systemd.services.vencloud = {
      description = "Vencloud Service";
      wantedBy = [ "multi-user.target" ];
      after = [
        "network.target"
        cfg.redisService
      ];
      requires = [ cfg.redisService ];
      environment = cfg.settings;
      serviceConfig = {
        ExecStart = "${cfg.package}/bin/backend";
        EnvironmentFile = cfg.environmentFiles;
        Restart = "always";

        # Basic hardening
        DynamicUser = true;
        KeyringMode = "private";
        ProtectClock = true;
        ProtectHostname = true;
        RestrictNamespaces = true;
        RestrictRealtime = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectSystem = "strict";
        PrivateDevices = true;
        PrivateTmp = true;
        PrivateUsers = true;
      };
    };
  };
}
