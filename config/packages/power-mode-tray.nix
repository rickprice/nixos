{
  lib,
  stdenvNoCC,
  python3,
  qt6,
}:

stdenvNoCC.mkDerivation {
  pname = "power-mode-tray";
  version = "1.0.0";

  src = ./power-mode-tray.py;
  dontUnpack = true;

  nativeBuildInputs = [ qt6.wrapQtAppsHook ];
  buildInputs = [
    qt6.qtbase
    (python3.withPackages (ps: [ ps.pyqt6 ]))
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/power-mode-tray
    sed -i '1i #!/usr/bin/env python3' $out/bin/power-mode-tray
    runHook postInstall
  '';

  # wrapQtAppsHook only wraps ELF binaries by itself.
  preFixup = ''
    patchShebangs --host $out/bin
    wrapQtApp $out/bin/power-mode-tray
  '';

  meta = {
    description = "Tray icon that starts and stops the audio apps and holds full power meanwhile";
    mainProgram = "power-mode-tray";
    platforms = lib.platforms.linux;
  };
}
