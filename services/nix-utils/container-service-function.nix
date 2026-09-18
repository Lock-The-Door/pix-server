{ lib, ... }: {
  mkContainerService = id: name:
    { portMapping ? { }, containerConfig, dataMountPoint, secretsPath
    , extraBindMounts, stateVersion }:
    let
      portMappingConfigs = lib.mapAttrs' (internalPort: hostPort: {
        services.caddy.virtualHosts."pix.pug-squeaker.ts.net:${hostPort}" = {
          extraConfig = "reverse_proxy 192.168.67.100:${internalPort}";
        };
        networking.firewall.allowedTCPPorts = [ hostPort ];
      }) portMapping;

    in { ... }: {
      inherit portMappingConfigs;

      systemd.tmpfiles.rules = [
        # Type Path              Mode  User Group Age Argument
        "d     /data/${name}  0700  root root  -   -"
      ];

      containers.${name} = {
        # Default container options
        autoStart = true;
        ephemeral = true;
        privateNetwork = true;
        privateUsers = "pick";

        hostAddress = "192.168.67.${id}";
        localAddress = "192.168.69.${id}";

        config = { ... }:
          {
            networking.firewall.allowedTCPPorts =
              [ builtins.attrNames portMapping ];
          } // containerConfig;

        bindMounts = {
          "/run/secrets/${name}:idmap" = lib.mkIf secretsPath {
            hostPath = "/etc/nixos/auth/${secretsPath}";
          };
          dataPath = lib.mkIf dataMountPoint {
            mountPoint = dataMountPoint;
            hostPath = "/data/${name}";
            isReadOnly = false;
          };
        } // extraBindMounts;

        system.stateVersion = stateVersion;
      };
    };
}
