{ pkgs, ... }:
{
  # daw is a laptop (IdeaPad 3 15ITL6, i5-1135G7) that's normally only used for
  # recording when it's plugged into the wall. Normally TLP picks the power
  # profile: "balanced" (power saving) on battery, "performance" on the charger.
  #
  # The tray icon (power-mode-tray) turns recording on and off: it starts or
  # stops the audio apps (audio-apps.target), and holds full performance while
  # they run, even if the charger is pulled.
  #
  # TLP names the settings after the power source, but they belong to the
  # profile: _ON_AC is performance and _ON_BAT is balanced, so recording on
  # battery uses the _ON_AC ones.
  #
  # musnix sets powerManagement.cpuFreqGovernor = "performance". With TLP
  # enabled, NixOS turns off its own cpufreq service and only passes that
  # value to TLP as a default, so the explicit governors below win.
  services.power-profiles-daemon.enable = false;

  services.tlp = {
    enable = true;

    # power-profiles-daemon's D-Bus interface on top of TLP. Lets the tray icon
    # (and Plasma's battery applet) switch profiles without root.
    pd.enable = true;

    settings = {
      # Follow the charger. These are TLP's defaults, spelled out because
      # power-mode-tray depends on them.
      TLP_AUTO_SWITCH = 2;
      TLP_PROFILE_AC = "PRF";
      TLP_PROFILE_BAT = "BAL";

      # intel_pstate only offers performance/powersave.
      CPU_SCALING_GOVERNOR_ON_AC = "performance";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_AC = "performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";
      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 0;

      # IdeaPad firmware profile (fan curve / power limits).
      PLATFORM_PROFILE_ON_AC = "performance";
      PLATFORM_PROFILE_ON_BAT = "low-power";

      # No link power saving at full performance, so PCIe/NVMe wakeups don't
      # add latency.
      PCIE_ASPM_ON_AC = "performance";
      PCIE_ASPM_ON_BAT = "powersupersave";
      RUNTIME_PM_ON_AC = "on";
      RUNTIME_PM_ON_BAT = "auto";

      # Never let audio power saving or USB autosuspend touch the sound
      # hardware: TLP already excludes USB audio by default, and the
      # UMC404HD (1397:0509) is listed explicitly as well.
      SOUND_POWER_SAVE_ON_AC = 0;
      USB_EXCLUDE_AUDIO = 1;
      USB_DENYLIST = "1397:0509";
    };
  };

  # Uses UPower (enabled by Plasma) to tell whether the laptop is on battery.
  home-manager.users.fprice.systemd.user.services.power-mode-tray = {
    Unit = {
      Description = "Recording mode tray icon";
      After = [
        "graphical-session.target"
        "stalonetray.service"
      ];
      PartOf = [ "graphical-session.target" ];
      StartLimitIntervalSec = 60;
      StartLimitBurst = 5;
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.power-mode-tray}/bin/power-mode-tray";
      Restart = "on-failure";
      RestartSec = 5;
      RestartSteps = 4;
      RestartMaxDelaySec = "32s";
      TimeoutStopSec = 10;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
