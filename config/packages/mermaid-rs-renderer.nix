{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage {
  pname = "mermaid-rs-renderer";
  # No tagged releases upstream yet; pinned to a known-good commit.
  version = "0.3.1-unstable-2026-09-06";

  src = fetchFromGitHub {
    owner = "1jehuang";
    repo = "mermaid-rs-renderer";
    rev = "3726ccbffe0e8032361eb9668694b24f77858060";
    hash = "sha256-Qt+s2mLyywVRHcFA0hxIxqsd/UafCcJq1FSFd4Cev0I=";
  };

  cargoHash = "sha256-UN5lDYuXJ0tDtHq8ha7b8oDK88hgSd0ut0OJbtVwod4=";

  # Skip the upstream test suite: it's a dozen-plus separate integration-test
  # binaries, each a full release build with LTO, which takes far longer
  # than the crate itself and isn't needed to use the CLI.
  doCheck = false;

  # Upstream's [profile.release] uses fat LTO + codegen-units = 1, which
  # exhausts RAM and swaps heavily on daw's 8GB. Their own `release-fast`
  # profile (thin LTO, 16 codegen units) is dramatically lighter to compile,
  # but buildRustPackage's buildType can't select it: cargo-build-hook.sh
  # exports `CARGO_PROFILE_${buildType@U}_STRIP`, and bash variable names
  # can't contain the hyphen in "release-fast". Patch [profile.release]
  # itself to those same lighter settings instead.
  postPatch = ''
    substituteInPlace Cargo.toml \
      --replace-fail 'lto = true' 'lto = "thin"' \
      --replace-fail 'codegen-units = 1' 'codegen-units = 16'
  '';

  # snacks.nvim's image module hardcodes the command name `mmdc` (mermaid-cli)
  # for Mermaid rendering; expose this renderer's `mmdr` binary under that
  # name too so snacks finds it. The args it's actually called with are
  # overridden separately in nvim's init.lua to match mmdr's CLI, since
  # mmdr doesn't understand mermaid-cli's flags.
  postInstall = ''
    ln -s $out/bin/mmdr $out/bin/mmdc
  '';

  # versionCheckHook substring-matches `version` against `mmdr --version`'s
  # output, but that's the real upstream version (e.g. "0.3.1") with no way
  # to express the pinned commit, so it can never match our "-unstable-DATE"
  # version string. Skip it rather than falsifying `version` to pass.
  doInstallCheck = false;

  meta = {
    description = "Fast Mermaid diagram renderer in pure Rust, no browser required";
    homepage = "https://github.com/1jehuang/mermaid-rs-renderer";
    license = lib.licenses.mit;
    mainProgram = "mmdr";
    platforms = lib.platforms.linux;
  };
}
