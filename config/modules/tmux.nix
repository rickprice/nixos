# System-wide tmux for hosts where not every account has a home-manager
# profile (tprice/eric: fprice logging in has no tmux otherwise). Mirrors
# fprice's own settings (config/home-manager/fprice/tmux.nix), including the
# default Ctrl-b prefix. Per-user home-manager tmux configs (tprice/eric use
# Ctrl-a) load after /etc/tmux.conf and still win for those users.
_:

{
  programs.tmux = {
    enable = true;
    escapeTime = 0;
    historyLimit = 10000;
    terminal = "screen-256color";
    extraConfig = ''
      set -g mouse on
      set -g base-index 1
      set -g focus-events on
      set -g allow-passthrough on
    '';
  };
}
