{ lib, rustPlatform, fetchFromGitHub, pkg-config, libx11, versionCheckHook }:

rustPlatform.buildRustPackage rec {
  pname = "inappropriate-video-handler";
  version = "0.6.0";

  src = fetchFromGitHub {
    owner = "rickprice";
    repo = "InappropriateVideoHandler";
    rev = "v${version}";
    hash = "sha256-fT/sa4upkhWawl5op49cTBimYGTUJHOFlwzr2s1sWQI=";
  };

  cargoHash = "sha256-uMvA0gj3V6iQTnm2CDIocZ5wJVhh4HX5t3Hh2CRfpvQ=";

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
