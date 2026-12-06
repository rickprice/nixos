# TEMPORARY PIN, shared by every host: linuxPackages_latest held at 7.3.4
# instead of 7.3.7.
#
# The Dec 2026 flake.lock bump moved _latest from 7.3.4 to 7.3.7, and fwork's
# locally built PREEMPT_RT 7.3.7 kernel hangs right after the LUKS passphrase
# prompt (nothing else in the repo, or in nixpkgs' kernel/boot modules,
# changed in that bump). This keeps the same 7.3 branch and nixpkgs kernel
# config, just the last version known to boot. daw/fwork get PREEMPT_RT on top
# via musnix (config/modules/musnix-audio.nix); tprice/eric use it as-is via
# etc/nixos/configuration.nix.
#
# Delete this pin (and use pkgs.linuxPackages_latest directly again) once
# nixpkgs ships a 7.3.x/7.4.x newer than 7.3.7; configuration.nix emits a
# warning when that happens.
{ pkgs }:
let
  pinnedVersion = "7.3.4";
  brokenVersion = "7.3.7";
  latest = pkgs.linuxPackages_latest;
in
{
  inherit pinnedVersion brokenVersion;
  latestVersion = latest.kernel.version;
  packages = pkgs.linuxPackagesFor (
    latest.kernel.override {
      argsOverride = {
        version = pinnedVersion;
        modDirVersion = pinnedVersion;
        src = pkgs.fetchurl {
          url = "mirror://kernel/linux/kernel/v7.x/linux-${pinnedVersion}.tar.xz";
          # From nixpkgs f68407657ad2's kernels-org.json (7.3 branch).
          hash = "sha256:07zx81c5n6bzj29b1di3m9fbba4l96m1mds0y0grk3jy57w6s6xi";
        };
      };
    }
  );
}
