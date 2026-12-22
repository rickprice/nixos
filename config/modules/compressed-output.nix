{ pkgs, ... }:
{
  # "Compressed Output": a virtual sink with the same compressor + limiter as
  # "UMC404HD Compressed", but playing to whatever the default output is
  # (normally the Bluetooth headphones) instead of the UMC404HD. Meant for
  # Chrome: move its stream here in pavucontrol's Playback tab, and WirePlumber
  # remembers the choice.
  services.pipewire = {
    # LADSPA plugins used by the graph.
    extraLadspaPackages = [
      pkgs.zam-plugins
      pkgs.ladspaPlugins
    ];

    extraConfig.pipewire."12-compressed-output" = {
      "context.modules" = [
        {
          name = "libpipewire-module-filter-chain";
          args = {
            "node.description" = "Compressed Output";
            "media.name" = "Compressed Output";
            "filter.graph" = import ./compressor-limiter-graph.nix;
            "capture.props" = {
              "node.name" = "compressed_output";
              "media.class" = "Audio/Sink";
              "audio.channels" = 2;
              "audio.position" = [
                "FL"
                "FR"
              ];
            };
            "playback.props" = {
              "node.name" = "compressed_output_play";
              # No target.object: follow the default sink, so this moves to the
              # headphones when they connect and back to the speakers when they
              # don't. WirePlumber never links a filter to its own sink, so
              # making this the default output can't loop.
              #
              # Passive: don't keep the headphones awake when nothing is playing.
              "node.passive" = true;
              "audio.channels" = 2;
              "audio.position" = [
                "FL"
                "FR"
              ];
            };
          };
        }
      ];
    };
  };

  # Picks which output each app plays to (also opened from pasystray's menu).
  environment.systemPackages = [ pkgs.pavucontrol ];
}
