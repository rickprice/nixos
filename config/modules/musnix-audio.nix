{ pkgs, ... }:
{
  musnix = {
    enable = true;

    # PREEMPT_RT, via musnix's "native RT" path: our kernel (linuxPackages_6_18,
    # above the 6.12 cutoff) gets PREEMPT_RT enabled through a structured
    # config override and rebuilt from source — no separately RT-patched kernel
    # package needed. This no longer builds from the binary cache, and every
    # out-of-tree kernel module rebuilds against the new kernel ABI, so expect
    # a long first build. No NVIDIA driver, no ZFS, and no other known hardware
    # incompatibility was found on daw/fwork for this.
    #
    # Pinned to the 6.18 LTS branch rather than linuxPackages_latest: the
    # Dec 2026 flake.lock bump moved _latest from 7.3.4 to 7.3.7, and the
    # locally built PREEMPT_RT 7.3.7 kernel left fwork unbootable (nothing
    # else in the repo or in nixpkgs' kernel/boot modules changed in that
    # bump). musnix builds RT with ignoreConfigErrors = true, so a stable
    # point release can silently produce a broken RT config; an LTS branch
    # gets far more RT testing and only takes backported fixes.
    kernel.realtime = true;
    kernel.packages = pkgs.linuxPackages_6_18;

    # musnix.rtirq.enable defaults to false even with kernel.realtime on, so
    # it needs setting explicitly. This is the piece most directly aimed at
    # the UMC404HD XRUNs: it reprioritizes IRQ threads against the RT
    # scheduler, and its default nameList ("snd usb i8042") is specifically
    # the sound/USB/keyboard-controller interrupts. das_watchdog is already
    # on automatically (its default tracks kernel.realtime).
    rtirq.enable = true;
  };
}
