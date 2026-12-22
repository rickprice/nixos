# Compressor + limiter filter graph (ZamCompX2 into a fast lookahead limiter),
# shared by the "UMC404HD Compressed" sink (umc404hd-pipewire.nix) and daw's
# "Compressed Output" sink (compressed-output.nix) so both sound the same.
# Needs zam-plugins and ladspaPlugins in services.pipewire.extraLadspaPackages.
{
  nodes = [
    {
      type = "ladspa";
      name = "comp";
      plugin = "ZamCompX2-ladspa";
      label = "ZamCompX2";
      control = {
        "Attack" = 5;
        "Release" = 150;
        "Knee" = 6;
        "Ratio" = 16;
        "Threshold" = -28;
        "Makeup" = 8;
        "Slew" = 1;
        "Stereo Detection" = 1;
        "Sidechain" = 0;
      };
    }
    {
      type = "ladspa";
      name = "limit";
      plugin = "fast_lookahead_limiter_1913";
      label = "fastLookaheadLimiter";
      control = {
        "Input gain (dB)" = 0;
        "Limit (dB)" = -1;
        "Release time (s)" = 0.3;
      };
    }
  ];
  links = [
    {
      output = "comp:Audio Output 1";
      input = "limit:Input 1";
    }
    {
      output = "comp:Audio Output 2";
      input = "limit:Input 2";
    }
  ];
  inputs = [
    "comp:Audio Input 1"
    "comp:Audio Input 2"
  ];
  outputs = [
    "limit:Output 1"
    "limit:Output 2"
  ];
}
