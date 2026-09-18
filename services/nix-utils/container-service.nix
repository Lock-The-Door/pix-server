{ lib, config, ... }:
let
  cfg = config.services.containerServices;

  portMapping = { }: {
    options = {
      servicePort = lib.mkOption { type = lib.types.port; };
      hostPort = lib.mkOption { type = lib.types.port; };
    };
  };

  # extraMountPointCfg = "";

  containerOpts = { name, ... }: {
    options = {
      name = lib.mkOption {
        type = lib.types.str;
        default = name; # Defaults to the attribute name
      };
      id = lib.mkOption {
        type = lib.types.ints.between 1 255;
        description = "A unique id for this container service";
      };
      portMapping = lib.mkOption {
        type = lib.types.listOf (lib.types.submodule portMapping);
        default = [ ];
      };
      dataMountPoint = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
      };
      secretsPath = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
      };
      extraBindMounts = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
      };
      containerConfig = lib.mkOption {
        type = lib.types.deferredModule;
        default = { };
      };
      systemVersion = lib.mkOption {
        type = lib.types.str;
        default = config.system.stateVersion;
      };
    };
  };
in {
  options.services.containerServices = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule containerOpts);
    default = { };
    description = "Declarative container instances.";
  };

  config = {
    # Generate the actual underlying NixOS containers
    #
    # Type Path              Mode  User Group Age Argument
    systemd.tmpfiles.rules =
      map (name: "d /data/${name} 0700 root root - -") builtins.attrNames cfg;

    containers = lib.mapAttrs (instanceName: instanceCfg: {
      # Default container options
      autoStart = true;
      ephemeral = true;
      privateNetwork = true;
      privateUsers = "pick";

      hostAddress = "192.168.67.${instanceCfg.id}";
      localAddress = "192.168.69.${instanceCfg.id}";

      config = { ... }:
        {
          networking.firewall.allowedTCPPorts =
            [ builtins.catAttrs "servicePort" instanceCfg.portMapping ];
        } // instanceCfg.containerConfig;

      bindMounts = {
        "/run/secrets/${instanceName}:idmap" =
          lib.mkIf instanceCfg.secretsPath {
            hostPath = "/etc/nixos/auth/${instanceCfg.secretsPath}";
          };
        dataPath = lib.mkIf instanceCfg.dataMountPoint {
          mountPoint = instanceCfg.dataMountPoint;
          hostPath = "/data/${instanceName}:idmap";
          isReadOnly = false;
        };
      }
      #// extraMountPointCfg
      ;

      system.stateVersion = instanceCfg.stateVersion;
    }) cfg;
  };
}
