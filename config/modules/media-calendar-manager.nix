# vim: set ts=2 sw=2 et:
# Runs the Axum webapp (media-calendar-manager, checked out under fprice's
# personal_repo) as a dedicated, unprivileged systemd service, serving HTTPS
# directly via rustls using the cert tailscale-cert.nix issues to
# /var/lib/tailscale-certs.
#
# Two instances run side by side on fwork: prod on 443 against its own
# checkout/DB, dev on 8443 against a separate checkout/DB. Both share the one
# Postgres instance (just different databases/roles) and the one Tailscale
# cert (the cert is per-hostname, not per-port, so both ports present it).
#
# Not Nix-packaged: this just execs the binary from a normal `cargo build
# --release` in each checkout. Re-running that build and `systemctl restart
# media-calendar-manager[-dev]` is how a code change gets deployed -- this is
# a personal dev webapp, not something that needs a reproducible Nix
# derivation of the Rust build.
{ pkgs, ... }:
let
  mkInstance =
    {
      name,
      user,
      projectDir,
      port,
      dbName,
      fileRootDir,
    }:
    {
      users.groups.${user} = { };
      users.users.${user} = {
        isSystemUser = true;
        group = user;
        # media-calendar-nas: write access to FILE_ROOT (below), shared by both
        # instances -- not "other", so nothing else on the box gets it for free.
        extraGroups = [
          "tailscale-certs"
          "media-calendar-nas"
        ];
        description = "${name} webapp service account";
      };

      # /home/fprice is 0700, so this service account can't otherwise
      # traverse into it to exec the built binary. This grants that one user
      # execute-only (traversal) access to that one directory -- everything
      # below it is already 0755, and this doesn't grant read/list on
      # /home/fprice itself.
      #
      # The explicit mask entry is load-bearing: /home/fprice's group
      # permission bits are `---`, so the ACL mask defaults to `---` too,
      # which silently caps the named-user entry's effective permission to
      # `---` regardless of what it says -- `getfacl` showed exactly this
      # ("u:media_calendar_manager:--x #effective:---"). Raising the mask to
      # `x` is what actually makes the entry effective.
      #
      # Lowercase `a+`, not `A+`: capital A recurses into every file and dir
      # under /home/fprice, which bumped the ACL mask on ~/.ssh and
      # ~/.keychain too and broke ssh-add/keychain's permission checks. Only
      # /home/fprice itself needs the grant.
      systemd.tmpfiles.rules = [
        "a+ /home/fprice - - - - u:${user}:X,m::x"
      ];

      services.postgresql = {
        ensureDatabases = [ dbName ];
        ensureUsers = [
          {
            name = user;
            ensureDBOwnership = true;
          }
        ];
      };

      systemd.services.${name} = {
        description = "Media Calendar Manager web app (${name})";
        # ffprobe, so starter projects (docs/nas-layout.md) measure each clip's real length
        # instead of falling back to its segment's planned one.
        path = [ pkgs.ffmpeg ];
        after = [
          "postgresql.service"
          "tailscale-cert.service"
          "network-online.target"
          # The company media share (FILE_ROOT) lives on its own rclone FUSE mount
          # (home-manager, config/home-manager/fprice/rclone-nas.nix). It's a user-session
          # unit, but systemd's system manager still sees the mount itself (it shows up in
          # `systemctl list-units --type=mount`), so ordering after its synthesized mount
          # unit works the same as any other filesystem.
          "mnt-NAS.mount"
        ];
        requires = [ "postgresql.service" ];
        wants = [
          "tailscale-cert.service"
          "network-online.target"
          # Soft, like tailscale-cert: the file share is optional (docs/deployment.md),
          # so a slow or failed mount shouldn't block the app from starting.
          "mnt-NAS.mount"
        ];
        wantedBy = [ "multi-user.target" ];

        environment = {
          DATABASE_URL = "postgres:///${dbName}?host=/run/postgresql";
          TLS_CERT_PATH = "/var/lib/tailscale-certs/cert.pem";
          TLS_KEY_PATH = "/var/lib/tailscale-certs/key.pem";
          PORT = toString port;
          # prod and dev each get their own subfolder, not the same one -- otherwise a
          # file either instance writes under FILE_ROOT would collide with the other's.
          FILE_ROOT = "/mnt/NAS/media-calendar-manager/${fileRootDir}";
        };

        serviceConfig = {
          Type = "simple";
          User = user;
          Group = user;
          WorkingDirectory = projectDir;
          ExecStart = "${projectDir}/target/release/media-calendar-manager";
          Restart = "on-failure";
          RestartSec = 5;

          # Binding a port < 1024 as a non-root user needs this one
          # capability; harmless to grant it even to the dev instance on
          # 8443, which doesn't need it.
          AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ];
          CapabilityBoundingSet = [ "CAP_NET_BIND_SERVICE" ];
          NoNewPrivileges = true;
        };
      };
    };
in
{
  imports = [
    (mkInstance {
      name = "media-calendar-manager";
      user = "media_calendar_manager";
      projectDir = "/home/fprice/Documents/Personal/personal_repo/media-calendar-manager";
      port = 443;
      dbName = "media_calendar_manager";
      fileRootDir = "prod";
    })
    (mkInstance {
      name = "media-calendar-manager-dev";
      user = "media_calendar_manager_dev";
      projectDir = "/home/fprice/Documents/Personal/personal_repo/media-calendar-manager-dev";
      fileRootDir = "dev";
      port = 8443;
      dbName = "media_calendar_manager_dev";
    })
  ];

  # 443: prod, for plain-LAN devices that aren't on the tailnet. 8443: dev,
  # same reasoning. Tailscale access needs no rule here -- tailscale0 is
  # already a trustedInterface (etc/nixos/configuration.nix).
  networking.firewall.allowedTCPPorts = [
    443
    8443
  ];

  # A fixed gid: config/home-manager/fprice/rclone-nas.nix's --gid flag needs the number
  # itself (home-manager can't see this system module's config), so it's spelled out
  # there too and the two have to be kept in sync by hand.
  users.groups.media-calendar-nas.gid = 2000;

  # /mnt/NAS is the mountpoint for config/home-manager/fprice/rclone-nas.nix's FUSE mount.
  # fusermount3 only lets a non-root user mount onto a directory they own, so this has to
  # create it (chowned to fprice) rather than let the mount's own ExecStartPre do it --
  # fprice can't create anything directly under root-owned /mnt. `d` alone doesn't replace
  # an existing node of the wrong type, so `r` removes whatever's there first -- in
  # practice either nothing (first boot), the old /mnt/NAS -> .../Dropbox/NAS symlink this
  # replaced, or (every later boot) the directory itself, empty again since tmpfiles runs
  # before the mount does.
  systemd.tmpfiles.rules = [
    "r /mnt/NAS - - - - -"
    "d /mnt/NAS 0755 fprice users -"
  ];

  # FUSE mounts only let the mounting user through at all, and without a filesystem's own
  # --default-permissions flag, FUSE skips Unix permission checks entirely rather than
  # falling back to them -- both are kernel-level checks, separate from a file's own
  # permission bits. media_calendar_manager[_dev] need past both to reach FILE_ROOT, so
  # the rclone NAS mount (config/home-manager/fprice/rclone-nas.nix) passes
  # --allow-other --default-permissions, which the kernel only honors --allow-other for
  # once user_allow_other is set here (--default-permissions needs no system-level
  # counterpart). Scoped to just that one mount, not fprice's general Dropbox mount.
  programs.fuse.userAllowOther = true;
}
