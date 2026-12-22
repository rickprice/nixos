{ pkgs, ... }:
{
  # VA-API driver for Intel integrated graphics (Broadwell / 5th gen and newer).
  # Mesa ships VA-API for AMD but not for Intel, so without this Chrome (and
  # anything else using libva) decodes video on the CPU. Chrome 159 enables
  # VA-API decoding by default, so it needs no extra flags. libva picks the
  # driver from the kernel driver in use, for both i915 and xe (daw).
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];
}
