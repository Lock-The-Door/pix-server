{ ... }: {
  imports = [
    ./pix-services.nix
    ./joplin-server.nix
    ./vencloud.nix
    ./vikunja.nix
    ./wakapi.nix
    ./croc.nix
    ./firefly-iii.nix
  ];
}
