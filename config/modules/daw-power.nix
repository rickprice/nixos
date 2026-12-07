_: {
  # daw is a laptop (IdeaPad 3 15ITL6, i5-1135G7) that's only used for
  # recording when it's plugged into the wall. So: normal laptop power saving
  # on battery, full performance on AC. TLP switches between the two
  # automatically when the charger is connected or pulled.
  #
  # musnix sets powerManagement.cpuFreqGovernor = "performance". With TLP
  # enabled, NixOS turns off its own cpufreq service and only passes that
  # value to TLP as a default, so the explicit AC/BAT governors below win.
  services.power-profiles-daemon.enable = false;

  services.tlp = {
    enable = true;
    settings = {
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

      # No link power saving on AC, so PCIe/NVMe wakeups don't add latency.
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
}
