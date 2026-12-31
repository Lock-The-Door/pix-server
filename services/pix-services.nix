# Creates a generic containerized service
{ lib, config, ... }:
with lib;
let
  socketNameForPort = port: "port-${toString port}.pxs";
in
{
  options.pixServices = {
    secretsPath = mkOption {
      type = types.path;
      default = "/etc/nixos/auth";
      description = "The base path for where secrets are stored and read from";
    };
    services =
      let
        endpoint = {
          options = {
            protocol = mkOption {
              type = types.enum [
                "tcp"
                "tls-terminated-tcp"
                "http"
                "https"
              ];
              description = "The protocol used to connect";
            };
            port = mkOption {
              type = types.port;
              description = "The port number used to connect";
            };
          };
        };
        portMapping = {
          options = {
            from = mkOption {
              type = types.submodule endpoint;
              default = {
                protocol = "https";
                port = 443;
              };
              description = "Where this service is accessed from the tailscale network";
            };
            to = mkOption {
              type = types.either types.port types.str;
              default = 80;
              description = "The port that the service is hosted on inside the service container or the name of the socket file located at /run/pix-service/sockets";
            };
          };
        };
        pixService = { name, config, ... }: {
          options = {
            enable = mkEnableOption "${name} pix service";
            config = mkOption {
              type = types.deferredModule;
              description = "The configuration of the service itself within the container";
            };
            portMappings = mkOption {
              type = types.listOf (types.submodule portMapping);
              description = "The port mappings for the service from tailscale to container";
            };
            networking = {
              enable = mkEnableOption "outbound internet access via proxy";
              tcpProxyEnable = mkEnableOption "configures a tcp link listening on 127.0.0.85:8855 connecting to the proxy's socket";
              # tunnelEnable = mkEnableOption "outbound internet access via tunnel interface connecting to the proxy";
              proxyType = mkOption {
                type = types.enum [
                  "auto"
                  "proxy"
                  "socks"
                ];
                description = "The type of proxy that the 3proxy instance should host";
                default = "auto";
              };
              targets = mkOption {
                type = types.listOf types.str;
                description = "The list of allowed targets (ips or hostnames) that this service is allowed to access";
              };
              unrestrictedNetworking = mkEnableOption "Allows fully unrestricted outbound access to the internet. Target list is ignored when this option is enabled";
            };
            dataDirs = mkOption {
              type = types.listOf types.path;
              default = [ "/var/lib/private/${name}" ];
              description = "Persistent data directories binded for the service";
            };
            enableSecrets = mkEnableOption "bind a secrets directory for this service";
            systemdSockets = mkOption {
              type = types.listOf types.str;
              default = [ ];
              description = "Names of systemd services to create activation sockets for in /run/pix-service/sockets";
              # Create sockets for socket to port mapping
              apply =
                merged:
                merged
                ++ map (mapping: socketNameForPort mapping.to) (
                  filter (mapping: isInt mapping.to) config.portMappings
                );
            };
          };
        };
      in
      mkOption {
        type = types.attrsOf (types.submodule pixService);
        default = { };
        description = "A containerized service running on pix, deployed as a tailscale service";
      };
  };

  config =
    let
      cfg = config.pixServices;
      enabledServices = filterAttrs (_: service: service.enable) cfg.services;
      dataDirCount = mapAttrs (_: service: length service.dataDirs) enabledServices;
    in
    {
      # Tailscale service config
      services.tailscale.serve = {
        enable = true;
        services = mapAttrs (name: service: {
          endpoints = listToAttrs (
            map (
              mapping:
              # genuinely don't even ask, I got no clue what tailscale was cooking
              nameValuePair "tcp:${toString mapping.from.port}"
                "${mapping.from.protocol}://unix:///run/pix-services/${name}/sockets/${
                  # If it's a path (name of the socket in the pix-server folder) use as is,
                  # otherwise it's a generated socket from this module that uses a special name based on the specified port number.
                  path.subpath.normalise (
                    "./" + (if isString mapping.to then mapping.to else "${socketNameForPort mapping.to}.socket")
                  )
                }"
            ) service.portMappings
          );
        }) enabledServices;
      };

      # Outbound networking via socket proxy
      services._3proxy = {
        enable = true;
        services = mapAttrsToList (name: service: {
          type = service.networking.proxyType;
          auth = [ "iponly" ];
          bindAddress = "unix:/var/lib/3proxy/${name}.pxs.socket";
          maxConnections = 32;
          acl = [
            {
              targets = service.networking.targets;
              rule = "allow";
            }
            (mkIf (!service.networking.unrestrictedNetworking) {
              rule = "deny";
            })
          ];
        }) (filterAttrs (_: service: service.networking.enable) enabledServices);
      };
      systemd.services."3proxy" =
        let
          containerNames = map (name: "container@${name}.service") (
            attrNames (filterAttrs (_: service: service.networking.enable) enabledServices)
          );
        in
        {
          before = containerNames;
          requiredBy = containerNames;
        };

      # Setting up directories to for bind mounting
      systemd.tmpfiles.rules = flatten (
        attrValues (
          mapAttrs (
            name: service:
            [
              "d '/run/pix-services/${name}' 0700 root root"
              "d '/run/pix-services/${name}/sockets' 0700 root root"
            ]
            ++ optionals (dataDirCount.${name} > 0) [ "d /data/${name} 0700 root root" ]
            ++ optionals (dataDirCount.${name} > 1) (
              # Create sub directories if we need multiple data directories based on the trailing name of the path we map to
              map (dir: "d '/data/${name}/${baseNameOf dir}' 0700 root root") service.dataDirs
            )
          ) enabledServices
        )
      );

      # Container configs
      containers = mapAttrs (name: service: {
        ephemeral = true;
        autoStart = true;
        privateUsers = "pick";
        privateNetwork = true;

        bindMounts = {
          # Folder of sockets hosting service endpoints
          "/run/pix-service/sockets:idmap" = {
            hostPath = "/run/pix-services/${name}/sockets";
            isReadOnly = false;
          };
          # If enabled, folder of secrets the service can read
          "/run/pix-service/secrets:idmap" = mkIf service.enableSecrets {
            hostPath = "${cfg.secretsPath}/${name}";
          };
          "/run/pix-service/outbound.pxs.socket:idmap" = mkIf service.networking.enable {
            hostPath = "/var/lib/3proxy/${name}.pxs.socket";
            isReadOnly = false;
          };
        }
        # If one persistent data directory is specified, bind the root of the service's data folder to it
        // optionalAttrs (dataDirCount.${name} == 1) {
          "${head service.dataDirs}:idmap" = {
            hostPath = "/data/${name}";
            isReadOnly = false;
          };
        }
        # If multiple data directories, bind them to subdirectories of the service's data directory
        // optionalAttrs (dataDirCount.${name} > 1) (
          genAttrs' service.dataDirs (
            dir:
            nameValuePair "${dir}:idmap" {
              hostPath = "/data/${name}/${baseNameOf dir}";
              isReadOnly = false;
            }
          )
        );

        config =
          { config, ... }:
          let
            tcpProxyName = "pix-service-tcp-proxy";
          in
          {
            imports = [ service.config ];

            systemd.sockets = (
              # Generate inbound sockets
              (genAttrs service.systemdSockets (socketName: {
                wantedBy = [ "sockets.target" ];
                socketConfig = {
                  ListenStream = "/run/pix-service/sockets/${socketName}.socket";
                  SocketMode = "0600";
                };
              }))
              //
                # Generate outbound sockets if tcp proxying is enabled
                (optionalAttrs service.networking.tcpProxyEnable {
                  ${tcpProxyName} = {
                    wantedBy = [ "sockets.target" ];
                    socketConfig = {
                      ListenStream = "127.0.0.85:8855";
                    };
                  };
                })
            );
            systemd.services = (
              # Auto-configured port-socket mapping
              genAttrs service.systemdSockets (
                socketName:
                {
                  requires = [ "${socketName}.socket" ];
                  after = [ "${socketName}.socket" ];
                }
                // (
                  let
                    port = match "^port-([0-9]+)\\.pxs$" socketName;
                  in
                  optionalAttrs (!(isNull port)) {
                    # For generated proxy mappings
                    serviceConfig.ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd 127.0.0.1:${head port}";
                  }
                )
              )
              //
                # Create a tcp proxy to the socket proxy if enabled
                optionalAttrs service.networking.tcpProxyEnable {
                  ${tcpProxyName} = {
                    requires = [ "${tcpProxyName}.socket" ];
                    after = [ "${tcpProxyName}.socket" ];
                    serviceConfig.ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd /run/pix-service/outbound.pxs.socket";
                  };
                }
            );

            # Set env variables for proxy
            networking.proxy.default = mkIf service.networking.tcpProxyEnable "http://127.0.0.85:8855";
            systemd.globalEnvironment = mkIf service.networking.tcpProxyEnable config.networking.proxy.envVars;
          };
      }) enabledServices;
    };

  meta = {

  };
}
