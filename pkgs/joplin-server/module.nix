{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.joplin-server;
  usePostgres = cfg.database.type == "pg";

  settingsFormat = lib.types.attrsOf (
    lib.types.nullOr (
      lib.types.oneOf [
        lib.types.bool
        lib.types.int
        lib.types.str
      ]
    )
  );

  renderSettingValue = v: if builtins.isBool v then lib.boolToString v else toString v;

  renderedSettings = lib.mapAttrs (_: renderSettingValue) (
    lib.filterAttrs (_: v: v != null) cfg.settings
  );

  startScript =
    if cfg.database.passwordFile == null then
      lib.getExe cfg.package
    else
      pkgs.writeShellScript "joplin-server-start" ''
        export POSTGRES_PASSWORD="$(< "$CREDENTIALS_DIRECTORY/postgres_password")"
        exec ${lib.getExe cfg.package}
      '';
in
{
  options.services.joplin-server = {
    enable = lib.mkEnableOption "Joplin Server, a self-hosted synchronization and sharing server for Joplin";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.joplin-server or (pkgs.callPackage ./package.nix { });
      defaultText = lib.literalExpression "pkgs.joplin-server";
      description = "The joplin-server package to use.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 22300;
      description = "TCP port on which Joplin Server listens.";
    };

    baseUrl = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "https://joplin.example.com";
      description = ''
        Public base URL at which Joplin Server is reachable (`APP_BASE_URL`).
        When `null`, Joplin Server defaults to `http://localhost:<port>`.
      '';
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to open the Joplin Server TCP port in the firewall.";
    };

    dataDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/joplin-server";
      description = ''
        State directory for Joplin Server logs, resources, and (when configured)
        SQLite database or filesystem content storage.
      '';
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "joplin-server";
      description = "User account under which Joplin Server runs.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "joplin-server";
      description = "Group under which Joplin Server runs.";
    };

    database = {
      type = lib.mkOption {
        type = lib.types.enum [
          "pg"
          "sqlite3"
        ];
        default = "pg";
        example = "sqlite3";
        description = ''
          Database engine used by Joplin Server. Upstream recommends PostgreSQL
          (`"pg"`) for production deployments; `"sqlite3"` is supported for
          lightweight setups.
        '';
      };

      createLocally = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Whether to automatically configure a local PostgreSQL database and
          matching role when `services.joplin-server.database.type` is `"pg"`.
        '';
      };

      host = lib.mkOption {
        type = lib.types.str;
        default = "/run/postgresql";
        example = "127.0.0.1";
        description = ''
          PostgreSQL host address or Unix domain socket directory.
        '';
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 5432;
        description = "PostgreSQL server port.";
      };

      name = lib.mkOption {
        type = lib.types.str;
        default = "joplin-server";
        description = "PostgreSQL database name.";
      };

      user = lib.mkOption {
        type = lib.types.str;
        default = "joplin-server";
        description = "PostgreSQL database user.";
      };

      passwordFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        example = "/run/secrets/joplin-server-db-password";
        description = ''
          Path to a file containing the PostgreSQL password (`POSTGRES_PASSWORD`).
          Not required when connecting via local Unix socket peer authentication
          (`database.createLocally = true`). Pass a string path so the secret is
          not copied into the Nix store.
        '';
      };

      sqlitePath = lib.mkOption {
        type = lib.types.path;
        default = "${cfg.dataDir}/db-prod.sqlite";
        defaultText = lib.literalExpression ''"''${config.services.joplin-server.dataDir}/db-prod.sqlite"'';
        description = ''
          Path to the SQLite database file when `database.type` is `"sqlite3"`.
        '';
      };
    };

    settings = lib.mkOption {
      type = settingsFormat;
      default = { };
      example = {
        SIGNUP_ENABLED = false;
        MAILER_ENABLED = true;
        MAILER_HOST = "smtp.example.com";
        MAILER_PORT = 465;
        STORAGE_DRIVER = "Type=Filesystem; Path=/var/lib/joplin-server/storage";
      };
      description = ''
        Environment configuration variables passed to Joplin Server.
        See upstream `packages/server/src/env.ts` for all supported options.
        Do not place secrets here; use `environmentFiles` or
        `database.passwordFile` instead.
      '';
    };

    environmentFiles = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      example = [ "/run/secrets/joplin-server.env" ];
      description = ''
        List of environment files loaded by systemd (`EnvironmentFile=`) to pass
        sensitive values such as `MAILER_AUTH_PASSWORD`, `POSTGRES_PASSWORD`, or
        `MFA_ENCRYPTION_KEY` without exposing them in the Nix store.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion =
          (usePostgres && cfg.database.createLocally)
          -> (cfg.database.user == cfg.user && cfg.database.name == cfg.database.user);
        message = ''
          services.joplin-server.database.createLocally requires services.joplin-server.user,
          services.joplin-server.database.user, and services.joplin-server.database.name to match
          for PostgreSQL peer authentication and database ownership.
        '';
      }
    ];

    services.postgresql = lib.mkIf (usePostgres && cfg.database.createLocally) {
      enable = true;
      ensureDatabases = [ cfg.database.name ];
      ensureUsers = [
        {
          name = cfg.database.user;
          ensureDBOwnership = true;
        }
      ];
    };

    services.joplin-server.settings = {
      APP_PORT = lib.mkDefault cfg.port;
      APP_BASE_URL = lib.mkIf (cfg.baseUrl != null) (lib.mkDefault cfg.baseUrl);
      DB_CLIENT = lib.mkDefault cfg.database.type;
      POSTGRES_HOST = lib.mkIf usePostgres (lib.mkDefault cfg.database.host);
      POSTGRES_PORT = lib.mkIf usePostgres (lib.mkDefault cfg.database.port);
      POSTGRES_DATABASE = lib.mkIf usePostgres (lib.mkDefault cfg.database.name);
      POSTGRES_USER = lib.mkIf usePostgres (lib.mkDefault cfg.database.user);
      SQLITE_DATABASE = lib.mkIf (!usePostgres) (lib.mkDefault (toString cfg.database.sqlitePath));
    };

    users.users = lib.mkIf (cfg.user == "joplin-server") {
      joplin-server = {
        isSystemUser = true;
        group = cfg.group;
        home = cfg.dataDir;
        description = "Joplin Server user";
      };
    };

    users.groups = lib.mkIf (cfg.group == "joplin-server") {
      joplin-server = { };
    };

    systemd.tmpfiles.settings."10-joplin-server" = lib.mkIf (cfg.dataDir != "/var/lib/joplin-server") {
      ${cfg.dataDir}.d = {
        inherit (cfg) user group;
        mode = "0750";
      };
    };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];

    systemd.services.joplin-server = {
      description = "Joplin Server synchronization and sharing service";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [
        "network-online.target"
      ]
      ++ lib.optionals (usePostgres && cfg.database.createLocally) [
        "postgresql.target"
      ];
      requires = lib.optionals (usePostgres && cfg.database.createLocally) [
        "postgresql.target"
      ];

      environment = renderedSettings // {
        NODE_ENV = "production";
        JOPLIN_STATE_DIR = cfg.dataDir;
        JOPLIN_TEMP_DIR = "/tmp/joplin-server";
      };

      serviceConfig = {
        Type = "simple";
        User = cfg.user;
        Group = cfg.group;
        WorkingDirectory = cfg.dataDir;
        ExecStart = startScript;
        Restart = "on-failure";
        RestartSec = 5;

        StateDirectory = lib.mkIf (cfg.dataDir == "/var/lib/joplin-server") "joplin-server";
        StateDirectoryMode = "0750";
        ReadWritePaths = lib.optionals (cfg.dataDir != "/var/lib/joplin-server") [ cfg.dataDir ];
        EnvironmentFile = cfg.environmentFiles;
        LoadCredential = lib.optional (
          cfg.database.passwordFile != null
        ) "postgres_password:${cfg.database.passwordFile}";

        # Hardening
        CapabilityBoundingSet = "";
        LockPersonality = true;
        NoNewPrivileges = true;
        PrivateDevices = true;
        PrivateTmp = true;
        PrivateUsers = true;
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "invisible";
        ProcSubset = "pid";
        ProtectSystem = "strict";
        RemoveIPC = true;
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        SystemCallArchitectures = "native";
        SystemCallFilter = [
          "@system-service"
          "~@privileged"
          "~@resources"
        ];
        UMask = "0077";
      };
    };

    meta.maintainers = [ ];
  };
}
