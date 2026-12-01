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
_:
let
  mkInstance =
    {
      name,
      user,
      projectDir,
      port,
      dbName,
    }:
    {
      users.groups.${user} = { };
      users.users.${user} = {
        isSystemUser = true;
        group = user;
        extraGroups = [ "tailscale-certs" ];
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
        after = [
          "postgresql.service"
          "tailscale-cert.service"
          "network-online.target"
          # The company media share (FILE_ROOT) lives on fprice's rclone Dropbox FUSE
          # mount (home-manager, config/home-manager/fprice/rclone-dropbox.nix). It's a
          # user-session unit, but systemd's system manager still sees the mount itself
          # (it shows up in `systemctl list-units --type=mount`), so ordering after its
          # synthesized mount unit works the same as any other filesystem.
          "home-fprice-Documents-Personal-Dropbox.mount"
        ];
        requires = [ "postgresql.service" ];
        wants = [
          "tailscale-cert.service"
          "network-online.target"
          # Soft, like tailscale-cert: the file share is optional (docs/deployment.md),
          # so a slow or failed mount shouldn't block the app from starting.
          "home-fprice-Documents-Personal-Dropbox.mount"
        ];
        wantedBy = [ "multi-user.target" ];

        environment = {
          DATABASE_URL = "postgres:///${dbName}?host=/run/postgresql";
          TLS_CERT_PATH = "/var/lib/tailscale-certs/cert.pem";
          TLS_KEY_PATH = "/var/lib/tailscale-certs/key.pem";
          PORT = toString port;
          FILE_ROOT = "/mnt/NAS/media-calendar-manager";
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
    })
    (mkInstance {
      name = "media-calendar-manager-dev";
      user = "media_calendar_manager_dev";
      projectDir = "/home/fprice/Documents/Personal/personal_repo/media-calendar-manager-dev";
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

  # A stable /mnt/NAS, so FILE_ROOT (or the settings page's saved file root) can name
  # one path regardless of where the actual share is mounted. Right now that's the NAS
  # folder inside fprice's rclone Dropbox FUSE mount; L+ re-points the symlink on every
  # activation if it ever changes.
  systemd.tmpfiles.rules = [
    "L+ /mnt/NAS - - - - /home/fprice/Documents/Personal/Dropbox/NAS"
  ];

  # FUSE mounts only let the mounting user (fprice) through, no matter what a file's own
  # permission bits say -- that's a kernel-level check, separate from Unix permissions
  # entirely. media_calendar_manager[_dev] need to get past it to reach FILE_ROOT, so the
  # rclone Dropbox mount (config/home-manager/fprice/rclone-dropbox.nix) passes
  # --allow-other, which the kernel only honors once user_allow_other is set here. This
  # opens the whole Dropbox mount to every local account, not just these two -- the
  # already-world-readable (755) Unix permissions underneath just apply to everyone now.
  programs.fuse.userAllowOther = true;
}
