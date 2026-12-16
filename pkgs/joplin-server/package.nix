{
  lib,
  stdenv,
  fetchFromGitHub,
  nodejs,
  yarn-berry_4,
  python3,
  pkg-config,
  makeBinaryWrapper,
  testers,
}:

let
  yarn-berry = yarn-berry_4;

  runtimeWorkspaces = [
    "fork-htmlparser2"
    "fork-sax"
    "fork-uslug"
    "htmlpack"
    "lib"
    "renderer"
    "server"
    "turndown"
    "turndown-plugin-gfm"
    "utils"
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "joplin-server";
  version = "3.7.6";

  src = fetchFromGitHub {
    owner = "laurent22";
    repo = "joplin";
    tag = "server-v${finalAttrs.version}";
    postFetch = ''
      # Remove file with non-ASCII filename that causes hash mismatches on Darwin
      rm -f $out/packages/app-cli/tests/support/photo*
    '';
    hash = "sha256-BZE4wpiJ0dCPkAhBY9Nl5tOy7B9xBwQg67WKlX4jv54=";
  };

  patches = [
    ./0001-fix-nix-store-paths.patch
  ];

  # Regenerate with:
  # yarn-berry-fetcher missing-hashes yarn.lock > missing-hashes.json
  missingHashes = ./missing-hashes.json;

  offlineCache = yarn-berry.fetchYarnBerryDeps {
    inherit (finalAttrs) src missingHashes;
    hash = "sha256-spxOGw9dIHGgFYy+iIpPZZZPyF2zDkJP6fWpjXUTURo=";
  };

  nativeBuildInputs = [
    yarn-berry.yarn-berry-offline
    yarn-berry.yarnBerryConfigHook
    (python3.withPackages (ps: [ ps.setuptools ])) # required by node-gyp to build sqlite3
    pkg-config
    makeBinaryWrapper
  ];

  buildInputs = [
    nodejs
  ];

  env = {
    # Defer install scripts until workspace node_modules shebangs are patched in buildPhase.
    YARN_ENABLE_SCRIPTS = "0";
    # Always invoke nixpkgs' patched offline Yarn rather than the upstream vendored release.
    YARN_IGNORE_PATH = "1";
  };

  postPatch = ''
    # Prevent root postinstall from building unrelated monorepo targets (desktop, mobile, cli).
    sed -i '/"postinstall":/d' package.json

    # Remove unused onenote-converter dependency from @joplin/lib, matching upstream Dockerfile.server.
    sed -i '/onenote-converter/d' packages/lib/package.json
  '';

  buildPhase = ''
    runHook preBuild

    for nm in packages/*/node_modules; do
      if [ -d "$nm" ]; then
        patchShebangs "$nm"
      fi
    done

    unset YARN_ENABLE_SCRIPTS
    yarn config set enableInlineBuilds true

    yarn workspaces focus \
      root \
      @joplin/server \
      @joplin/tools \
      @joplin/lib \
      @joplin/renderer \
      @joplin/utils \
      @joplin/htmlpack

    yarn workspaces foreach -vi \
      --topological-dev \
      --recursive \
      --from @joplin/server \
      run build

    yarn workspaces foreach -vi \
      --topological-dev \
      --recursive \
      --from @joplin/server \
      run tsc

    # Strip devDependencies before installing into $out.
    sed -i 's/"postinstall": ".*"/"postinstall": ""/' packages/*/package.json
    yarn workspaces focus --production @joplin/server

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    libdir="$out/lib/joplin-server"
    mkdir -p "$libdir/packages" "$out/bin"

    cp -r --preserve=links package.json node_modules "$libdir/"

    for ws in ${lib.escapeShellArgs runtimeWorkspaces}; do
      cp -r --preserve=links "packages/$ws" "$libdir/packages/$ws"
    done

    # Clean up build-only node-gyp tooling, sqlite3 intermediate C build artifacts,
    # and dangling workspace symlinks pointing to uninstalled client packages.
    rm -rf "$libdir/node_modules/node-gyp"
    find "$libdir" -type d \( -name "build-tmp-napi-*" -o -path "*/sqlite3/deps" \) -prune -exec rm -rf {} +
    find "$libdir" -xtype l -delete

    install -Dm644 packages/server/LICENSE.md "$out/share/licenses/joplin-server/LICENSE.md"

    makeWrapper ${lib.getExe nodejs} "$out/bin/joplin-server" \
      --set-default NODE_ENV production \
      --add-flags "$libdir/packages/server/dist/index.js"

    runHook postInstall
  '';

  passthru = {
    inherit (finalAttrs) offlineCache;
    tests = {
      version = testers.testVersion {
        package = finalAttrs.finalPackage;
      };
      nixos = testers.runNixOSTest {
        name = "joplin-server";
        nodes.server = {
          imports = [ ../../modules/joplin-server.nix ];
          services.joplin-server = {
            enable = true;
            package = finalAttrs.finalPackage;
            settings.MAX_TIME_DRIFT = 0;
          };
        };
        testScript = ''
          server.wait_for_unit("joplin-server.service")
          server.wait_for_open_port(22300)
          server.succeed("curl -fsS http://localhost:22300/api/ping | grep -q '\"status\":\"ok\"'")
          server.succeed("curl -fsS http://localhost:22300/login | grep -q 'Joplin'")
        '';
      };
    };
  };

  meta = {
    description = "Self-hosted synchronization and sharing server for Joplin";
    longDescription = ''
      Joplin Server is the official synchronization and note-sharing server for
      Joplin applications, supporting note synchronization, end-to-end
      encryption, note publishing, and multi-user notebook sharing.
    '';
    homepage = "https://joplinapp.org";
    changelog = "https://github.com/laurent22/joplin/blob/server-v${finalAttrs.version}/readme/about/changelog/server.md";
    license = lib.licenses.unfree;
    maintainers = [ ];
    mainProgram = "joplin-server";
    platforms = lib.platforms.unix;
  };
})
