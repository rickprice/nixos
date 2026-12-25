# vim: set ts=2 sw=2 et:
# Runs the Axum webapp (media-calendar-manager, checked out under fprice's
# personal_repo) as a dedicated, unprivileged systemd service, speaking plain
# HTTP on a loopback-only port behind NGINX, which terminates TLS with the
# cert tailscale-cert.nix issues to /var/lib/tailscale-certs. Set up per the
# app's docs/nginx-passkeys.md (option C: our own already-trusted cert).
#
# Two instances run side by side on fwork: prod (public 443 -> app 3000) and
# dev (public 8443 -> app 3001), each against its own checkout/DB. Both share
# the one Postgres instance (just different databases/roles) and the one
# Tailscale cert (the cert is per-hostname, not per-port, so both ports
# present it).
#
# Passkeys (PUBLIC_URL) are bound to the exact host name below. Changing it
# later invalidates every passkey anyone has registered, so don't.
#
# Not Nix-packaged: this just execs the binary from a normal `cargo build
# --release` in each checkout. Re-running that build and `systemctl restart
# media-calendar-manager[-dev]` is how a code change gets deployed -- this is
# a personal dev webapp, not something that needs a reproducible Nix
# derivation of the Rust build.
{ config, pkgs, ... }:
let
  host = "fwork.tailae9398.ts.net";

  mkInstance =
    {
      name,
      user,
      projectDir,
      publicPort,
      appPort,
      dbName,
      fileRootDir,
      twoFactorKey,
    }:
    let
      publicUrl = "https://${host}" + (if publicPort == 443 then "" else ":${toString publicPort}");
    in
    {
      users.groups.${user} = { };
      users.users.${user} = {
        isSystemUser = true;
        group = user;
        # media-calendar-nas: write access to FILE_ROOT (below), shared by both
        # instances -- not "other", so nothing else on the box gets it for free.
        # (No tailscale-certs any more: NGINX holds the TLS key, not the app.)
        extraGroups = [ "media-calendar-nas" ];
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
          "network-online.target"
          # Soft: the file share is optional (docs/deployment.md),
          # so a slow or failed mount shouldn't block the app from starting.
          "mnt-NAS.mount"
        ];
        wantedBy = [ "multi-user.target" ];

        environment = {
          DATABASE_URL = "postgres:///${dbName}?host=/run/postgresql";
          # No TLS_CERT_PATH/TLS_KEY_PATH: plain HTTP, only for NGINX (see the
          # firewall rule below that keeps these ports off the tailnet).
          PORT = toString appPort;
          # Turns on passkeys; must be exactly what's in the browser's address bar.
          PUBLIC_URL = publicUrl;
          # Required: the app won't start without it. Encrypts everyone's TOTP
          # secrets, so it must never be regenerated once it exists -- see the
          # one-time setup in the comment on twoFactorKey at the bottom.
          # %d: where LoadCredential (below) puts it, readable by this unit only.
          TWO_FACTOR_KEY_FILE = "%d/two-factor.key";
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
          LoadCredential = "two-factor.key:${twoFactorKey}";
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
      publicPort = 443;
      appPort = 3000;
      dbName = "media_calendar_manager";
      fileRootDir = "prod";
      twoFactorKey = "/var/lib/secrets/two-factor.key";
    })
    (mkInstance {
      name = "media-calendar-manager-dev";
      user = "media_calendar_manager_dev";
      projectDir = "/home/fprice/Documents/Personal/personal_repo/media-calendar-manager-dev";
      fileRootDir = "dev";
      publicPort = 8443;
      appPort = 3001;
      dbName = "media_calendar_manager_dev";
      twoFactorKey = "/var/lib/secrets/two-factor-dev.key";
    })
  ];

  # Two-factor keys (TWO_FACTOR_KEY_FILE above), made ONCE by hand, as root --
  # never in Nix (it would land world-readable in /nix/store), and never again
  # once they exist (every enrolled authenticator depends on them). Back them
  # up somewhere other than the database backups:
  #   sudo install -d -m 700 /var/lib/secrets
  #   sudo sh -c 'umask 077; openssl rand -base64 32 > /var/lib/secrets/two-factor.key'
  #   sudo sh -c 'umask 077; openssl rand -base64 32 > /var/lib/secrets/two-factor-dev.key'

  services.nginx =
    let
      appLocation = appPort: {
        proxyPass = "http://127.0.0.1:${toString appPort}";
        # Host, X-Forwarded-For, X-Forwarded-Proto: the app needs all three (the
        # per-IP sign-in limit and the audit log go by X-Forwarded-For).
        recommendedProxySettings = true;
        extraConfig = ''
          # The app sees plain HTTP, so NGINX marks its session cookie HTTPS-only.
          proxy_cookie_flags ~ secure;

          # Uploads: no limit here -- the app enforces its own per file
          # (UPLOAD_LIMIT_MB) -- and stream straight through, not to NGINX's disk.
          client_max_body_size 0;
          proxy_request_buffering off;

          # Time to save a big upload or look through the NAS.
          proxy_read_timeout 600s;
          proxy_send_timeout 600s;
        '';
      };
      tls = {
        sslCertificate = "/var/lib/tailscale-certs/cert.pem";
        sslCertificateKey = "/var/lib/tailscale-certs/key.pem";
      };
    in
    {
      enable = true;
      recommendedTlsSettings = true;
      # No HSTS/CSP here: the app sends its own, and doubled policies conflict.
      virtualHosts = {
        mcm-prod = tls // {
          serverName = host;
          # Also the default server, so plain-LAN devices hitting the raw IP
          # still reach prod (with a cert name warning and no passkeys).
          default = true;
          forceSSL = true; # port 80 redirects to https
          locations."/" = appLocation 3000;
        };
        mcm-dev = tls // {
          serverName = host;
          onlySSL = true;
          listen = [
            {
              addr = "0.0.0.0";
              port = 8443;
              ssl = true;
            }
            {
              addr = "[::]";
              port = 8443;
              ssl = true;
            }
          ];
          locations."/" = appLocation 3001;
        };
      };
    };

  # `mcm-build [checkout]`: the deploy build for either instance (run as fprice
  # in its checkout, then `systemctl restart media-calendar-manager[-dev]`).
  #
  # The binary runs straight from target/, but links against LibRaw, lcms2,
  # glibc etc. from the repo's `nix develop` shell -- store paths nothing else
  # keeps alive, so a `nix-collect-garbage` could delete them out from under
  # the running service (the app's docs/nginx-passkeys.md warns about this).
  # After building, this registers exactly the interpreter + RPATH store paths
  # the new binary uses as indirect GC roots under target/gcroots/, replacing
  # the previous build's (stale ones in /nix/var/nix/gcroots/auto are dropped
  # by the GC itself once their link is gone).
  #
  # Also bakes in the build-command gotchas: SQLX_OFFLINE (no DB role for
  # fprice; the repo ships a .sqlx/ cache), no inherited DATABASE_URL, and
  # touching main.rs so a migrations-only change is still re-embedded by
  # sqlx::migrate!().
  environment.systemPackages = [
    (pkgs.writeShellApplication {
      name = "mcm-build";
      runtimeInputs = [
        config.nix.package
        pkgs.coreutils
        pkgs.patchelf
      ];
      text = ''
        cd "''${1:-.}"
        [[ -f Cargo.toml && -f flake.nix ]] || {
          echo "mcm-build: $PWD is not a media-calendar-manager checkout" >&2
          exit 1
        }

        touch src/main.rs
        env -u DATABASE_URL SQLX_OFFLINE=true nix develop --command cargo build --release

        bin=target/release/media-calendar-manager
        roots=target/gcroots
        rm -rf "$roots"
        mkdir -p "$roots"

        declare -A seen=()
        IFS=: read -ra entries <<<"$(patchelf --print-interpreter "$bin"):$(patchelf --print-rpath "$bin")"
        for entry in "''${entries[@]}"; do
          [[ $entry == /nix/store/* ]] || continue
          # /nix/store/<hash>-<name>/lib/... -> /nix/store/<hash>-<name>
          path=/nix/store/$(cut -d/ -f4 <<<"$entry")
          [[ -z ''${seen[$path]+x} ]] || continue
          seen[$path]=1
          nix-store --add-root "$roots/''${path#/nix/store/}" --realise "$path" >/dev/null
        done
        echo "mcm-build: built $PWD/$bin; GC roots: ''${#seen[@]} store paths under $roots/"
      '';
    })
  ];

  # NGINX reads the Tailscale cert's key via this group (tailscale-cert.nix
  # makes key.pem group-readable by it).
  users.users.nginx.extraGroups = [ "tailscale-certs" ];
  systemd.services.nginx = {
    after = [ "tailscale-cert.service" ];
    wants = [ "tailscale-cert.service" ];
  };

  # 80 (redirect) / 443: prod, 8443: dev -- for plain-LAN devices; tailscale0
  # is already a trustedInterface (etc/nixos/configuration.nix).
  networking.firewall.allowedTCPPorts = [
    80
    443
    8443
  ];
  # The app always binds 0.0.0.0, and tailscale0 being trusted would otherwise
  # expose its plain-HTTP ports to the tailnet, around NGINX (no TLS, and
  # spoofable X-Forwarded-For). Refuse them on everything but loopback,
  # inserted ahead of the trusted-interface accept.
  networking.firewall.extraCommands = ''
    ip46tables -I nixos-fw 1 -p tcp -m multiport --dports 3000,3001 ! -i lo -j nixos-fw-refuse
  '';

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
