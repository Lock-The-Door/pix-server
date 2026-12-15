{ lib, pkgs, ... }: {
  systemd.tmpfiles.rules = [
    "d /data/technitium 0700 root root - -"
  ];
  fileSystems."/var/lib/private/technitium-dns-server" = {
    depends = [ "/data" ];
    device = "/data/technitium";
    fsType = "none";
    options = [ "bind" ];
  };

  systemd.services.technitium-dns-server.serviceConfig = {
    WorkingDirectory = lib.mkForce null;
    BindPaths = lib.mkForce null;
  };
  systemd.services.technitium-dns-server.environment.LD_LIBRARY_PATH = "${pkgs.libmsquic.out}/lib";
  services.technitium-dns-server = {
    enable = true;
    openFirewall = true;
    firewallUDPPorts = [
      53
      853
    ];
    firewallTCPPorts = [
      53
      443
      853
      53443
    ];
  };

  # Certificate update
  systemd.services.technitium-tailscale-cert = {
    description = "Export and renew Tailscale TLS certificate (.pfx) for Technitium DNS";
    after = [
      "network-online.target"
      "tailscaled.service"
    ];
    wants = [
      "network-online.target"
      "tailscaled.service"
    ];
    unitConfig.RequiresMountsFor = [ "/var/lib/private/technitium-dns-server" ];

    path = [
      pkgs.tailscale
      pkgs.openssl
      pkgs.jq
      pkgs.coreutils
      pkgs.diffutils
    ];

    serviceConfig = {
      Type = "oneshot";
      User = "root";
    };

    script = ''
      set -euo pipefail

      TARGET_DIR="/var/lib/private/technitium-dns-server"
      TMP_DIR="$(mktemp -d)"
      trap 'rm -rf "$TMP_DIR"' EXIT

      # Detect this node's MagicDNS FQDN (strips trailing dot)
      DOMAIN="$(tailscale status --json | jq -r '.Self.DNSName | rtrimstr(".")')"

      # Fetches cached cert or triggers automatic renewal if expiry is near
      tailscale cert \
        --cert-file "$TMP_DIR/tls.crt" \
        --key-file "$TMP_DIR/tls.key" \
        "$DOMAIN"

      # Skip rewriting .pfx if the certificate hasn't changed (avoids unnecessary reloads)
      if [ -f "$TARGET_DIR/tailscale.crt" ] && cmp -s "$TMP_DIR/tls.crt" "$TARGET_DIR/tailscale.crt"; then
        exit 0
      fi

      # Bundle cert + private key into passwordless .pfx
      openssl pkcs12 -export \
        -out "$TMP_DIR/tailscale.pfx" \
        -inkey "$TMP_DIR/tls.key" \
        -in "$TMP_DIR/tls.crt" \
        -passout pass:

      # Match ownership to the DynamicUser currently owning $TARGET_DIR
      chown nobody:nogroup "$TMP_DIR/tls.crt" "$TMP_DIR/tailscale.pfx"
      chmod 0600 "$TMP_DIR/tls.crt" "$TMP_DIR/tailscale.pfx"

      # Atomic move into place so Technitium sees a clean timestamp update
      mv -f "$TMP_DIR/tailscale.pfx" "$TARGET_DIR/pix.pfx"

      systemctl try-restart technitium-dns-server.service
    '';
  };

  systemd.timers.technitium-tailscale-cert = {
    description = "Daily check for Tailscale TLS certificate renewal";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      RandomizedDelaySec = "1h";
      Persistent = true;
    };
  };
}
