{ pkgs, ... }:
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
    kernel.packages = pkgs.linuxPackages_latest;

    # musnix.rtirq.enable defaults to false even with kernel.realtime on, so
    # it needs setting explicitly. This is the piece most directly aimed at
    # the UMC404HD XRUNs: it reprioritizes IRQ threads against the RT
    # scheduler, and its default nameList ("snd usb i8042") is specifically
    # the sound/USB/keyboard-controller interrupts. das_watchdog is already
    # on automatically (its default tracks kernel.realtime).
    rtirq.enable = true;
  };

  # PipeWire's user service doesn't get the @audio rtprio limit, so its
  # module-rt falls back to rtkit, whose default cap (20) put the audio
  # data-loop at RR 20 -- below the IRQ threads (FIFO 50) that threadirqs
  # creates, so ordinary interrupts could preempt it. Let rtkit grant up to
  # 89 so PipeWire gets its intended priority 88, still under rtirq's
  # sound/USB IRQ threads.
  security.rtkit.args = [
    "--our-realtime-priority=90"
    "--max-realtime-priority=89"
  ];
}
