{ ... }: {
  imports = [ ./pix-services.nix ];

  pixServices.services.vikunja = {
    config = { lib, ... }: {
      services.vikunja = {
        enable = true;
        frontendScheme = "https";
        frontendHostname = "vikunja.pug-squeaker.ts.net";
        # Postgres over its unix socket with peer auth: the DynamicUser "vikunja"
        # maps onto the "vikunja" role, so no password is needed.
        database = {
          type = "postgres";
          host = "/run/postgresql";
        };
      };

      # ParadeDB (pg_search) provides Vikunja's full-text search. Vikunja turns it
      # on by itself when the extension exists in its database.
      services.postgresql = {
        enable = true;
        extensions = ps: [ ps.pg_search ];
        settings.shared_preload_libraries = [ "pg_search" ];
        ensureDatabases = [ "vikunja" ];
        ensureUsers = [
          {
            name = "vikunja";
            ensureDBOwnership = true;
          }
        ];
      };

      # Extensions with C code have to be created by a superuser, so do it in the
      # setup unit (runs as postgres, after ensureDatabases, before postgresql.target).
      # ALTER ... UPDATE upgrades the extensions' SQL objects when nixpkgs bumps versions.
      # unaccent (from postgres contrib) makes search ignore accents.
      systemd.services.postgresql-setup.script = lib.mkAfter ''
        psql -d vikunja -v ON_ERROR_STOP=1 \
          -c 'CREATE EXTENSION IF NOT EXISTS pg_search;' \
          -c 'ALTER EXTENSION pg_search UPDATE;' \
          -c 'CREATE EXTENSION IF NOT EXISTS unaccent;' \
          -c 'ALTER EXTENSION unaccent UPDATE;'
      '';

      # Ensure Vikunja refuses to start rather than silently degrading if
      # postgresql-setup.service fails.
      systemd.services.vikunja.requires = [ "postgresql.target" ];

      system.stateVersion = "26.05";
    };

    dataDirs = [
      "/var/lib/private/vikunja"
      "/var/lib/postgresql"
    ];

    portMappings = [
      {
        to = 3456;
      }
    ];
  };
}
