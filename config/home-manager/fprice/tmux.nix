_:

{
  programs.tmux = {
    enable = true;
    shortcut = "b"; # Ctrl-b prefix (default)
    escapeTime = 0;
    historyLimit = 10000;
    terminal = "screen-256color";
    extraConfig = ''
      set -g mouse on
      set -g base-index 1
      # autoread (nvim) needs focus events; snacks.nvim's image rendering
      # needs the kitty graphics protocol passed through to WezTerm.
      set -g focus-events on
      set -g allow-passthrough on
    '';
  };
}
