{ lib, rustPlatform, fetchFromGitHub, pkg-config, libx11, versionCheckHook }:

rustPlatform.buildRustPackage rec {
  pname = "inappropriate-video-handler";
  version = "0.7.0";

  src = fetchFromGitHub {
    owner = "rickprice";
    repo = "InappropriateVideoHandler";
    rev = "v${version}";
    hash = "sha256-bq+La+TxjaCpIT6QF/eUg8zjlMqKwDMF9gDf63GmlZU=";
  };

  cargoHash = "sha256-xfE3+Va44YiZ4VwBp3a8Kq8R/WeYfw6cz3tOshSFA/U=";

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
