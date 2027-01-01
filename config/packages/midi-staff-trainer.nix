{ lib, rustPlatform, fetchFromGitHub, pkg-config, makeWrapper, alsa-lib, libGL, libxkbcommon, wayland,
  libx11, libxcursor, libxrandr, libxi, dbus, fontconfig, versionCheckHook }:

rustPlatform.buildRustPackage rec {
  pname = "midi-staff-trainer";
  version = "0.4.18";

  src = fetchFromGitHub {
    owner = "rickprice";
    repo = "midi-staff-trainer";
    rev = "v${version}";
    hash = "sha256-MKrX4dPmJ6ySCjyhU1o+RZG359oQkNHxetZe4p6pRBw=";
  };

  cargoHash = "sha256-4D/LV7qe4tHl1yXskuRQ0qLXRBNlFtkJ5N4cAbk6H3w=";

  doCheck = false;

  nativeBuildInputs = [ pkg-config makeWrapper ];

  buildInputs = [
    alsa-lib
    libGL
    libxkbcommon
    wayland
    libx11
    libxcursor
    libxrandr
    libxi
  ];

  # All loaded with dlopen at run time: dbus opens the file picker,
  # fontconfig finds fonts for characters the built-in ones lack.
  postInstall = ''
    wrapProgram $out/bin/midi-staff-trainer \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [
        libxkbcommon
        libGL
        wayland
        dbus
        fontconfig
      ]}
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = with lib; {
    description = "Interactive MIDI keyboard to musical staff trainer";
    homepage = "https://github.com/rickprice/midi-staff-trainer";
    license = licenses.bsd3;
    mainProgram = "midi-staff-trainer";
    platforms = platforms.linux;
  };
}
