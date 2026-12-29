{
  lib,
  buildGo127Module,
  fetchFromGitHub,
}:
let
  version = "0.0.2";
in
buildGo127Module {
  pname = "vencloud";
  version = version;
  src = fetchFromGitHub {
    owner = "vencord";
    repo = "vencloud";
    rev = "v${version}";
    sha256 = "sha256-ZsAqAX/I4JsWOkxQ3lYvPkPNzymseEhL9Nyi8kfmRrw=";
  };

  vendorHash = "sha256-nGxHuz2an8xLvdNmA0t/ggV2sxX9pn9SbIT3XZb0SQE=";

  meta = {
    description = "Vencloud is Vencord's API for cloud settings sync!";
    homepage = "https://github.com/Vencord/Vencloud";
    changelog = "https://github.com/Vencord/Vencloud/releases/tag/v${version}";
    license = lib.licenses.agpl3Only;
    maintainers = [ ];
    mainProgram = "backend";
    platforms = lib.platforms.unix;
  };
}
