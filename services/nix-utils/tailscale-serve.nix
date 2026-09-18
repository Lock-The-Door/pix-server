{ pkgs, name, protocol, port, target, targetService }: {
  systemd.services."tailscale-serve-${name}-${port}" = {
    wantedBy = [ targetService ];
    requires = [ "tailscaled.service" ];
    after = [ "tailscaled.service" targetService ];
    serviceConfig = {
      ExecStart =
        "${pkgs.tailscale}/bin/tailscale serve --service=svc:${name} --${protocol}=${port} ${target}";
      ExecStop = "${pkgs.tailscale}/bin/tailscale serve drain svc:${name}";
    };
  };
}
