# vim: set ts=2 sw=2 et:
{ config, lib, pkgs, ... }:
let
  cfg = config.services.postgresql;
  # Major-version upgrade target. Moving `package` straight to this would
  # start an empty cluster in /var/lib/postgresql/<new> (the old data stays
  # in /var/lib/postgresql/<old>, untouched), so migrate first:
  #   1. switch to this config, then as root run `upgrade-pg-cluster`
  #      (stops postgres and the media-calendar-manager services, which
  #      require it, then pg_upgrade's the old cluster into the new dir);
  #   2. set `package` below to `newPostgres` and switch again;
  #   3. run the vacuumdb command pg_upgrade prints.
  # Recipe from the NixOS manual's PostgreSQL "Upgrading" section.
  newPostgres = pkgs.postgresql_19;
in
{
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_18;
    # Unix socket only, no TCP listener: a local dev web app connects over
    # the socket with peer auth, so there's nothing to open in the firewall
    # and no network-facing attack surface.
    enableTCPIP = false;
  };

  # fwork runs a PREEMPT_RT audio kernel (musnix-audio.nix). RT threads
  # always preempt plain SCHED_OTHER processes like postgres regardless of
  # cgroup weight, so it can't cause audio dropouts by stealing the CPU core
  # a JACK/pipewire RT thread is running on. The real risk is everything
  # else on the system: a bursty query or autovacuum run competing with the
  # DAW's non-RT work (GUI, plugin UI, disk I/O while recording). Capping
  # memory and deprioritizing CPU/IO keeps it from ever being the thing that
  # makes a session feel sluggish.
  systemd.services.postgresql.serviceConfig = {
    MemoryHigh = "512M";
    MemoryMax = "1G";
    CPUWeight = 10;
    IOWeight = 10;
  };

  environment.systemPackages = lib.optional (cfg.package.psqlSchema != newPostgres.psqlSchema) (
    pkgs.writeShellScriptBin "upgrade-pg-cluster" ''
      set -eux
      systemctl stop postgresql

      export NEWDATA="/var/lib/postgresql/${newPostgres.psqlSchema}"
      export NEWBIN="${newPostgres}/bin"

      export OLDDATA="${cfg.dataDir}"
      export OLDBIN="${cfg.finalPackage}/bin"

      install -d -m 0700 -o postgres -g postgres "$NEWDATA"
      cd "$NEWDATA"
      sudo -u postgres "$NEWBIN/initdb" -D "$NEWDATA" ${lib.escapeShellArgs cfg.initdbArgs}

      sudo -u postgres "$NEWBIN/pg_upgrade" \
        --old-datadir "$OLDDATA" --new-datadir "$NEWDATA" \
        --old-bindir "$OLDBIN" --new-bindir "$NEWBIN" \
        "$@"
    ''
  );
}
