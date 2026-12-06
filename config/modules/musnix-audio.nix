{ pkgs, ... }:
let
  # Shared 7.3.4 pin (see config/lib/pinned-kernel.nix); musnix adds PREEMPT_RT.
  pinned = import ../lib/pinned-kernel.nix { inherit pkgs; };
in
{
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
    kernel.packages = pinned.packages;

    # musnix.rtirq.enable defaults to false even with kernel.realtime on, so
    # it needs setting explicitly. This is the piece most directly aimed at
    # the UMC404HD XRUNs: it reprioritizes IRQ threads against the RT
    # scheduler, and its default nameList ("snd usb i8042") is specifically
    # the sound/USB/keyboard-controller interrupts. das_watchdog is already
    # on automatically (its default tracks kernel.realtime).
    rtirq.enable = true;
  };
}
