let
  ports = [
    9009
    9010
    9011
    9012
    9013
  ];
in
{ ... }: {
  imports = [ ./pix-services.nix ];

  pixServices.services.croc = {
    config = { config, pkgs, lib, ... }:
      let
        cfg = config.services.croc;
      in
      {
        services.croc = {
          enable = true;
          inherit ports;
          pass = "";
        };

        systemd.services.croc.serviceConfig.ExecStart = lib.mkForce
          "${pkgs.croc}/bin/croc ${
            lib.optionalString (cfg.pass != "") "--pass '${cfg.pass}'"
          } ${lib.optionalString cfg.debug "--debug"} relay --ports ${
            lib.concatMapStringsSep "," toString cfg.ports
          }";

        system.stateVersion = "26.05";
      };

    dataDirs = [ ];

    portMappings = map (port: {
      from = {
        protocol = "tcp";
        inherit port;
      };
      to = port;
    }) ports;
  };
}
