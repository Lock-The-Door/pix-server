{ ... }: {
  imports = [
    ./pix-services.nix
    ../pkgs/joplin-server/module.nix
  ];

  pixServices.services.joplin-server = {
    config = { ... }: {
      services.joplin-server = {
        enable = true;
        baseUrl = "joplin.pug-squeaker.ts.net";
        settings = {
          SIGNUP_ENABLED = true;
        };
      };

      system.stateVersion = "26.05";
    };

    portMappings = {
      to = 22300;
    };
  };
}
