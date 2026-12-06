{ lib, pkgs, ... }:
let
  # TEMPORARY PIN: linuxPackages_latest at 7.3.4 instead of 7.3.7.
  #
  # The Dec 2026 flake.lock bump moved _latest from 7.3.4 to 7.3.7, and the
  # locally built PREEMPT_RT 7.3.7 kernel hangs fwork right after the LUKS
  # passphrase prompt (nothing else in the repo, or in nixpkgs' kernel/boot
  # modules, changed in that bump). This keeps the same 7.3 branch and the
  # same nixpkgs kernel config, just the last version known to boot here.
  # Delete this pin (and use pkgs.linuxPackages_latest directly again) once
  # nixpkgs ships a 7.3.x/7.4.x newer than 7.3.7; the warning below fires
  # when that happens.
  pinnedVersion = "7.3.4";
  brokenVersion = "7.3.7";
  latest = pkgs.linuxPackages_latest;
  pinnedLatest = pkgs.linuxPackagesFor (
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
in
{
  warnings = lib.optional (latest.kernel.version != brokenVersion) ''
    musnix-audio.nix: linuxPackages_latest is now ${latest.kernel.version}
    (not ${brokenVersion}); the ${pinnedVersion} RT kernel pin can probably be
    removed. Try kernel.packages = pkgs.linuxPackages_latest again.
  '';

  musnix = {
    enable = true;

    # PREEMPT_RT, via musnix's "native RT" path: our kernel (linuxPackages_latest,
    # well above the 6.12 cutoff) gets PREEMPT_RT enabled through a structured
    # config override and rebuilt from source — no separately RT-patched kernel
    # package needed. This no longer builds from the binary cache, and every
    # out-of-tree kernel module rebuilds against the new kernel ABI, so expect
    # a long first build. No NVIDIA driver, no ZFS, and no other known hardware
    # incompatibility was found on daw/fwork for this.
    kernel.realtime = true;
    kernel.packages = pinnedLatest;

    # musnix.rtirq.enable defaults to false even with kernel.realtime on, so
    # it needs setting explicitly. This is the piece most directly aimed at
    # the UMC404HD XRUNs: it reprioritizes IRQ threads against the RT
    # scheduler, and its default nameList ("snd usb i8042") is specifically
    # the sound/USB/keyboard-controller interrupts. das_watchdog is already
    # on automatically (its default tracks kernel.realtime).
    rtirq.enable = true;
  };
}
