{ lib, rustPlatform, fetchFromGitHub, pkg-config, libx11, versionCheckHook }:

rustPlatform.buildRustPackage rec {
  pname = "inappropriate-video-handler";
  version = "0.8.0";

  src = fetchFromGitHub {
    owner = "rickprice";
    repo = "InappropriateVideoHandler";
    rev = "v${version}";
    hash = "sha256-mnTb1ExRdec3QK3SiyBZ1NJCX/vT/KhyI63C0EqwLgw=";
  };

  cargoHash = "sha256-1cpLOcQTsrUXjbaPthAKJzqN6xepbyXSkP9gDjKDH60=";

  doCheck = false;

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ libx11 ];

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = with lib; {
    description = "Handles inappropriate video content";
    homepage = "https://github.com/rickprice/InappropriateVideoHandler";
    license = licenses.mit;
    mainProgram = "inappropriate-video-handler";
    platforms = platforms.linux;
  };
}
