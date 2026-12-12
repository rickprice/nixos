_: {
  # No tap-to-click (also disables tap-and-drag, i.e. double-tap); matches
  # daw's explicit touchpad settings in flake.nix. Physical clicks still work.
  services.libinput.touchpad.tapping = false;

  # power-profiles-daemon conflicts with TLP; disable it so TLP owns the CPU.
  services.power-profiles-daemon.enable = false;

  services.tlp = {
    enable = true;
    settings = {
      CPU_SCALING_GOVERNOR_ON_AC = "performance";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";

      CPU_ENERGY_PERF_POLICY_ON_AC = "performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "power";
    };
  };
}
