_: {
  # WirePlumber's ACP priority heuristic picks "Analog Surround 2.1 Input" for
  # the H6 (it groups the 4 capture channels into front/rear surround roles
  # instead of flat numbered ports). Prefer the "pro-audio" profile instead,
  # which exposes all channels as plain mono ports. This only matters the
  # first time the device is seen on a given host/user — after that
  # WirePlumber persists the chosen profile itself in
  # ~/.local/state/wireplumber/default-profile, keyed by device.name below.
  services.pipewire.wireplumber.extraConfig."51-h6-pro-audio" = {
    "device.profile.priority.rules" = [
      {
        matches = [
          { "device.name" = "alsa_card.usb-ZOOM_Corporation_H6_000000000000-00.2"; }
        ];
        actions.update-props.priorities = [ "pro-audio" ];
      }
    ];
  };
}
