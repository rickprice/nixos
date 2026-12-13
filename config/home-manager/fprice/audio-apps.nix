_:

{
  # Gate for the audio/MIDI apps (everything except PipeWire/WirePlumber
  # themselves). The apps don't start on their own any more: this target
  # Wants= them, and each of them is PartOf= it, so
  #
  #   systemctl --user start audio-apps.target   (alias: audio-on)
  #   systemctl --user stop audio-apps.target    (alias: audio-off)
  #
  # brings the whole set up or down together. A single app can still be
  # started or stopped on its own with its own unit name.
  #
  # Enabled (WantedBy=display-ready.target) by default, so on fwork the apps
  # start at login once the monitor layout has settled, exactly as before.
  # daw turns that off in flake.nix, so there nothing starts until you ask.
  systemd.user.targets.audio-apps = {
    Unit = {
      Description = "Audio/MIDI apps (Non-Mixer-XT, MIDI routing, Guitarix, ...)";
      # After display-ready so that when it is pulled in at login, the
      # windowed apps still wait for the monitor layout (see autorandr.nix).
      # Only ordering, not Requires=: a manual start works without it.
      After = [
        "graphical-session.target"
        "display-ready.target"
        "pipewire.service"
        "wireplumber.service"
      ];
      PartOf = [ "graphical-session.target" ];
      Wants = [
        "non-mixer-xt.service"
        "midi-daemon.service"
        "midi-auto-connector.service"
        # touchosc.service: disabled 2026-11-20, see non-fprice.nix.
        "midi-staff-trainer.service"
        "guitarix.service"
        "qpwgraph.service"
      ];
    };
    Install.WantedBy = [ "display-ready.target" ];
  };

  programs.zsh.shellAliases = {
    audio-on = "systemctl --user start audio-apps.target";
    audio-off = "systemctl --user stop audio-apps.target";
  };
}
