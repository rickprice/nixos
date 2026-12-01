{ pkgs, ... }:

{
  # A separate rclone mount of just the Dropbox "NAS" folder, at /mnt/NAS -- not a
  # subdirectory reached through the general-purpose rclone-dropbox.nix mount. That mount
  # only lets fprice (the mounting user) through at all, and rclone's own access checks
  # (without --default-permissions) don't honor Unix permission bits for anyone else
  # either, so media-calendar-manager's service accounts (config/modules/
  # media-calendar-manager.nix) couldn't reach FILE_ROOT through it no matter what was set
  # on the directories themselves. This mount passes both flags itself, scoped to only
  # this folder, so the general Dropbox mount's access stays fprice-only as before.
  # Also means swapping the backing store later (a real NAS/SMB share, say) only touches
  # this one unit, not anything fprice's desktop or Syncthing depend on.
  systemd.user.services.rclone-nas = {
    Unit = {
      Description = "Rclone NAS FUSE mount (media-calendar-manager's FILE_ROOT)";
      After = [ "network-online.target" ];
      Wants = [ "network-online.target" ];
    };
    Service = {
      Type = "notify";
      # --default-permissions: without it FUSE skips Unix permission checks entirely and
      # lets rclone's own (non-standard) access check decide, which denied every UID but
      # fprice even with --allow-other. With it, the kernel enforces --dir-perms/
      # --file-perms/--gid below like any normal filesystem: read/traverse for everyone,
      # write only for group media-calendar-nas (gid 2000, config/modules/
      # media-calendar-manager.nix) -- the two service accounts, for when the app starts
      # writing under FILE_ROOT, not literally anyone on the box.
      ExecStart = "${pkgs.rclone}/bin/rclone mount Dropbox:NAS /mnt/NAS --allow-other --default-permissions --dir-perms 0775 --file-perms 0664 --gid 2000 --vfs-cache-mode full --vfs-cache-max-size 50G --dir-cache-time 1h --poll-interval 30s";
      ExecStop = "${pkgs.fuse3}/bin/fusermount3 -u /mnt/NAS";
      Restart = "on-failure";
      RestartSec = 5;
      TimeoutStopSec = 15;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
