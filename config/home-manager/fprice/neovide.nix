{ pkgs, ... }:

{
  # Replaces the old obsidian.service: same "always running, pinned to ADM"
  # shape, now launching Neovide instead. className =? "neovide" in xmonad's
  # manageHook pins its window to ADM the way doShift did before.
  systemd.user.services.neovide = {
    Unit = {
      Description = "Neovide GUI";
      # Not WantedBy anything -- only started via display-ready.target (see
      # its definition above), so its window doesn't map before the monitor
      # layout settles.
      After = [
        "graphical-session.target"
        "display-ready.target"
      ];
      PartOf = [ "graphical-session.target" ];
      StartLimitIntervalSec = 60;
      StartLimitBurst = 5;
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.neovide}/bin/neovide";
      Restart = "always";
      RestartSec = 2;
      RestartSteps = 4;
      RestartMaxDelaySec = "32s";
      TimeoutStopSec = 10;
    };
  };
}
