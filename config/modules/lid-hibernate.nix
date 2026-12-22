_: {
  # Hibernate when the lid is closed, on battery or plugged in. The systemd
  # default is suspend, which keeps draining the battery.
  #
  # Needs the 16G swap from config/disko/ (resumeDevice = true). With an
  # external monitor connected, closing the lid does nothing (systemd's
  # HandleLidSwitchDocked default), so the laptop can be used closed on a desk.
  services.logind.settings.Login = {
    HandleLidSwitch = "hibernate";
    HandleLidSwitchExternalPower = "hibernate";
  };

  # logind handles the lid in XMonad and at the login screen, but in a Plasma
  # session powerdevil takes it over and would suspend instead. This is the
  # system-wide default; anything set in ~/.config/powerdevilrc still wins.
  # LidAction 2 = hibernate.
  environment.etc."xdg/powerdevilrc".text = ''
    [AC][SuspendAndShutdown]
    LidAction=2

    [Battery][SuspendAndShutdown]
    LidAction=2

    [LowBattery][SuspendAndShutdown]
    LidAction=2
  '';
}
