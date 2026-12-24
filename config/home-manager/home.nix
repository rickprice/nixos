_:

{
  home = {
    username = "fprice";
    homeDirectory = "/home/fprice";
    stateVersion = "26.05";
  };

  imports = [
    ./fprice/packages.nix
    ./fprice/photo-splitter.nix
    ./fprice/shell.nix
    ./fprice/git.nix
    ./fprice/neovim.nix
    ./fprice/tmux.nix
    ./fprice/session-variables.nix
    ./fprice/mime-apps.nix
    ./image-viewer.nix
    ./fprice/wired.nix
    ./fprice/meteo-qt.nix
    ./fprice/chrome.nix
    ./fprice/xmonad.nix
    ./fprice/claude-skills.nix
    ./fprice/libfm.nix
    ./fprice/autorandr.nix
    ./fprice/audio-apps.nix
    ./fprice/discord.nix
    ./fprice/guitarix.nix
    ./fprice/neovide.nix
    ./fprice/qpwgraph.nix
    ./fprice/midi-staff-trainer.nix
    ./fprice/dunst.nix
    ./fprice/picom.nix
    ./fprice/flameshot.nix
    ./fprice/tray-applets.nix
    ./fprice/rclone-dropbox.nix
    ./fprice/rclone-nas.nix
    ./fprice/kdenlive.nix
    ./fprice/xscreensaver.nix
    ./fprice/onepassword.nix
  ];
}
