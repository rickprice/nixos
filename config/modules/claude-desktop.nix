# Claude Desktop, from the community flake aaddrick/claude-desktop-debian,
# which repackages Anthropic's official Linux .deb (not in nixpkgs).
# Takes that flake as its argument: import ./claude-desktop.nix claude-desktop
#
# Update with `nix flake update claude-desktop`; the app never updates itself.
claude-desktop: { pkgs, ... }: {
  nixpkgs.overlays = [ claude-desktop.overlays.default ];

  # The plain package rather than claude-desktop-fhs: the FHS one runs the app
  # in a bubblewrap sandbox, where sudo and much of /etc are missing from the
  # Claude Code sessions it starts. The cost is no Cowork, which needs the FHS
  # package plus the kvm group and the vhost_vsock module.
  environment.systemPackages = [ pkgs.claude-desktop ];

  # Chromium picks its keyring from the desktop name and may not recognise
  # XMonad, which would mean signing in again at every launch. Name the Secret
  # Service explicitly; KWallet's ksecretd provides it in XMonad and Plasma.
  environment.sessionVariables.CLAUDE_PASSWORD_STORE = "gnome-libsecret";
}
