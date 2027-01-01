# nixos
My NixOS configuration (flake-based)

## Machines

| Hostname | Type    | User    | Keyboard | Disk encryption |
|----------|---------|---------|----------|-----------------|
| daw      | Laptop  | fprice  | Dvorak   | Yes (LUKS)      |
| fwork    | Desktop | fprice  | Dvorak   | Yes (LUKS)      |
| tprice   | Laptop  | tprice  | QWERTY   | No              |
| eric     | Laptop  | eric    | QWERTY   | No              |
| eric2    | Laptop  | eric    | QWERTY   | No              |

## Structure

```text
flake.nix                        # Flake entry point (nixpkgs, home-manager, plasma-manager, disko)
etc/nixos/
  configuration.nix              # Shared system configuration (all machines)
  hardware-configuration.nix     # Shared hardware config (kernel modules, CPU)
config/
  disko/
    encrypted.nix                # Disk layout for daw and fwork (LUKS + ext4 on /dev/nvme0n1)
    plain.nix                    # Disk layout for tprice, eric and eric2 (plain ext4 on /dev/nvme0n1)
  home-manager/
    home.nix                     # Home Manager config for fprice (daw, fwork); gtk.css calendar 150%
    non-fprice.nix               # Non suite (non-mixer-xt, non-timeline-xt) for fprice (daw, fwork only)
    syncthing-fprice.nix         # Syncthing service + package for fprice (fwork only)
    tprice.nix                   # Home Manager config for tprice; gtk.css calendar 150%
    eric.nix                     # Home Manager config for eric (eric, eric2)
  packages/
    non-mixer-xt.nix             # Custom package: Stazed's non-mixer-xt (not in nixpkgs)
    non-timeline-xt.nix          # Custom package: Stazed's non-timeline-xt (not in nixpkgs)
    ...                         # Other custom packages (see flake.nix overlay for the full list)
  xmobar/
    xmobarrc                     # xmobar config for fprice; date/time click opens gsimplecal
    xmobarrc-tprice              # xmobar config for tprice; date/time click opens gsimplecal
    xmobarrc-eric                # xmobar config for eric (eric, eric2)
  xmonad/
    xmonad.hs                    # XMonad config for fprice (fwork, daw)
    xmonad-tprice.hs             # XMonad config for tprice
    xmonad-eric.hs               # XMonad config for eric (eric, eric2)
  modules/
    laptop.nix                   # Laptop power management via TLP (daw, tprice, eric, eric2); performance on AC, powersave on battery
    lid-hibernate.nix            # Hibernate on lid close (daw, tprice, eric, eric2)
    intel-video.nix              # Intel VA-API driver for hardware video decoding (daw, tprice, eric, eric2)
    syncthing.nix                # Syncthing firewall ports (fwork only); device IDs documented here
    claude-desktop.nix           # Claude Desktop from a community flake (fwork only)
    virtualisation.nix           # libvirtd + virt-manager + qemu, KVM (fwork only)
    midi-daemon.nix              # MIDI routing daemon (all machines)
    umc404hd-udev.nix            # udev rules for the Behringer UMC404HD (daw and fwork)
    compressed-output.nix        # "Compressed Output" sink: compressor + limiter into the default output, e.g. Bluetooth headphones (daw)
    daw-power.nix                # daw's power management via TLP, plus the recording mode tray icon
NukeAndInstall.sh                # Bootstrap script (for rebuilding an existing daw install)
```

## Fresh install (any machine)

### 1. Boot the NixOS installer

Write the NixOS ISO to a USB drive and boot from it. Either the graphical or minimal ISO works. If using the graphical ISO, open a terminal from the desktop before proceeding.

### 2. Connect to the internet

Ethernet is detected automatically. For Wi-Fi:
```bash
sudo systemctl start wpa_supplicant
wpa_cli
```
```text
> add_network
> set_network 0 ssid "YourNetwork"
> set_network 0 psk "YourPassword"
> enable_network 0
> quit
```

Verify connectivity:
```bash
ping -c 3 nixos.org
```

### 3. Clone this repo

```bash
nix-shell -p git
git clone https://github.com/rickprice/nixos.git /tmp/nixos
exit
```

### 4. Partition and format the disk

**For daw or fwork** (LUKS encryption — you will be prompted to set a passphrase):
```bash
sudo nix run --extra-experimental-features 'nix-command flakes' github:nix-community/disko -- --mode disko /tmp/nixos/config/disko/encrypted.nix
```

**For tprice, eric or eric2** (no encryption):
```bash
sudo nix run --extra-experimental-features 'nix-command flakes' github:nix-community/disko -- --mode disko /tmp/nixos/config/disko/plain.nix
```

Disko partitions, formats, and mounts everything under `/mnt` automatically. The disk used is `/dev/nvme0n1`.

### 5. Activate swap

Disko formats a 16 GB swap partition (or LVM logical volume for the encrypted layout) during step 4, but does not always activate it in the live installer environment. Activate it manually before installing:

**For daw or fwork** (encrypted — LVM logical volume):
```bash
sudo swapon /dev/vg/swap
```

**For tprice, eric or eric2** (plain — partition):
```bash
sudo swapon /dev/nvme0n1p2
```

Verify it is active:
```bash
swapon --show
```

### 6. Disable suspend and screensaver

Failing to completely (never) disable automatic suspend causes the machine to hang and drop dead during the install.

### 7. Install NixOS

Replace `<hostname>` with `daw`, `fwork`, `tprice`, `eric`, or `eric2`. The `--option` flags limit parallelism to match what the installed config enforces, preventing OOM kills during the build:
```bash
sudo nixos-install --flake /tmp/nixos#<hostname>
```

You will be prompted to set a root password at the end.

### 8. Set user passwords

```bash
sudo nixos-enter --root /mnt
passwd fprice    # on daw or fwork
# or:
passwd tprice    # on tprice
passwd eric      # on eric or eric2
exit
```

### 9. Reboot into the new system

```bash
reboot
```

Remove the USB drive when prompted.

### 10. After first boot — put the repo in place

Log in, then clone the repo and run the bootstrap script to symlink it to `/etc/nixos`:
```bash
git clone https://github.com/rickprice/nixos.git ~/nixos
~/nixos/NukeAndInstall.sh
```

### 11. Rebuild to confirm everything is wired up

Use `boot` rather than `switch`: it builds the new generation and makes it the default for the next boot without changing the running system, so a bad change can't break the live session and the previous generation stays in the boot menu as a rollback.

```bash
sudo nixos-rebuild boot --flake /etc/nixos#<hostname>
```

If flakes are not yet enabled on the freshly booted system:
```bash
sudo nixos-rebuild boot --flake /etc/nixos#<hostname> --option extra-experimental-features 'nix-command flakes'
```

Reboot to apply it. After that, flakes will be enabled and you can use the shell alias (which runs `nixos-rebuild boot`; reboot afterwards to apply) for future rebuilds:
```bash
rebuild
```

### 12. Connect to Tailscale

`services.tailscale.enable` is already on from the first rebuild, but the node still needs to authenticate:
```bash
sudo tailscale up
```
Open the printed login link in a browser and sign in to add this machine to the tailnet. See [Tailscale and DNS](#tailscale-and-dns) for how DNS is wired up.

### 13. Pair Syncthing (fwork only)

`daw`, `tprice`, `eric`, and `eric2` don't run Syncthing (see [Syncthing](#syncthing)). On `fwork`, the service starts automatically but needs this machine's device ID added to the devices it should sync with:
```bash
syncthing cli config system status | grep myID
```
Add the ID to the other device's Syncthing config (declaratively, if it's also managed by this flake) and add that device's ID here in `config/home-manager/syncthing-fprice.nix`, then run `rebuild`. See [Adding a new device](#adding-a-new-device) for the full steps.

## Installing on a disk set up externally (e.g. by the NixOS installer)

The normal install uses disko to partition and generate `fileSystems` entries. If the disk was partitioned by some other means (e.g. the NixOS graphical installer), the disko module will still try to generate `fileSystems` based on what it expects and may not match what is actually on disk.

To handle this, capture the real filesystem layout and remove disko from the machine entry in `flake.nix`:

### 1. Generate a hardware configuration from the mounted system

With the target partitions mounted under `/mnt`:
```bash
nixos-generate-config --root /mnt --show-hardware-config > /tmp/nixos/etc/nixos/hardware-configuration.nix
```

This replaces the shared `hardware-configuration.nix` with one that includes real `fileSystems` entries for the actual partition layout.

### 2. Remove the disko module for that machine in `flake.nix`

Disko must not be included when it did not create the partitions, because it would generate conflicting `fileSystems` entries. Edit `flake.nix` and remove `disko.nixosModules.disko` and the disko disk config (e.g. `./config/disko/encrypted.nix`) from that machine's module list.

### 3. Install as normal

```bash
sudo nixos-install --flake /tmp/nixos#<hostname>
```

> **Note:** The modified `hardware-configuration.nix` is machine-specific. Commit it only if this machine will always use the same partition layout, or keep it local.

## How it works

- `flake.nix` pins nixpkgs (`nixos-26.05`), home-manager (`release-26.05`), plasma-manager, and disko.
- Home Manager runs as a NixOS module — no separate `home-manager switch` needed.
- Disk layouts are declared in `config/disko/` and applied at install time. All machines use `/dev/nvme0n1`. Each layout sets `resumeDevice = true` on the swap so disko wires up `boot.resumeDevice` to the actual device node — no manual override needed in `flake.nix`. `encrypted.nix` is used by `daw` and `fwork`; `plain.nix` by `tprice`, `eric`, and `eric2`.
- `NukeAndInstall.sh` symlinks the repo root to `/etc/nixos` so `flake.nix` is available at `/etc/nixos/flake.nix`.
- `hardware-configuration.nix` contains kernel modules suited to Intel NVMe hardware. If a machine has significantly different hardware, run `nixos-generate-config --no-filesystems` on it after install and commit the result.

## Configuring Dropbox (rclone FUSE mount)

Dropbox is mounted via rclone as a FUSE filesystem and managed by a systemd user service (`rclone-dropbox.service`). The service starts automatically, but you must configure the rclone remote once per user account.

### 1. Check if the remote is already configured

```bash
rclone listremotes
```

If `Dropbox:` appears in the output, skip to step 3.

### 2. Configure the rclone Dropbox remote

```bash
rclone config
```

In the interactive wizard:
1. Press `n` to create a new remote
2. Name it exactly `Dropbox`
3. Choose `dropbox` as the storage type
4. Follow the OAuth flow — a browser window will open to authenticate with Dropbox

### 3. Start the mount service

```bash
systemctl --user start rclone-dropbox.service
systemctl --user status rclone-dropbox.service
```

Mount points by user:
- `fprice` — `~/Documents/Personal/Dropbox`
- `tprice` — `~/Documents/Dropbox`

The service starts automatically on login once configured.

## Backing up to the external drive

`BackupComputer` (`config/scripts/BackupComputer.sh`, daw and fwork) copies `/etc`, `/home` and all of Dropbox to the drive mounted at `/run/media/fprice/Backup`. Run it by hand, without sudo:

```bash
BackupComputer --dry-run   # show what would be copied and deleted
BackupComputer
```

Dropbox goes to `home/fprice/Documents/Personal/Dropbox` on the drive. By default, files deleted from the computer or Dropbox are also deleted from the drive; the comments at the top of the script say how to turn that off.

## Tailscale and DNS

Tailscale is enabled on all machines (`services.tailscale.enable`). DNS is handled by `systemd-resolved` (`services.resolved.enable`).

Without resolved, Tailscale's `resolvconf` hook overwrites `/etc/resolv.conf` with only its MagicDNS servers (100.100.100.100), completely displacing the local router DNS. Any hiccup in MagicDNS breaks all DNS resolution. With resolved running, `tailscaled` detects it and registers MagicDNS per-interface via D-Bus instead, leaving the local DNS and global fallbacks (1.1.1.1, 9.9.9.9) intact.

To check DNS status after a rebuild:
```bash
resolvectl status
```

## Syncthing

Syncthing runs on **fwork only** as a user-level service for `fprice`. (`daw` uses Dropbox for file sync and does not run Syncthing.)

Configuration lives in `config/home-manager/syncthing-fprice.nix`, which is imported only by fwork's modules in `flake.nix`. It starts after the rclone Dropbox FUSE mount and networking are ready.

Devices and folders are declared in Nix — `syncthing-init.service` (generated by home-manager) applies them via the API on each rebuild. To add or remove a device or folder, edit `syncthing-fprice.nix` and run `rebuild`.

Firewall ports opened automatically on fwork (via `config/modules/syncthing.nix`):
- TCP/UDP 22000 — sync traffic
- UDP 21027 — local peer discovery

Known device IDs are documented as comments in `config/modules/syncthing.nix`.

### Adding a new device

1. Get the new device's ID: **Actions → Show ID** in its web UI, or `syncthing cli config system status | grep myID`.
2. Add it to `services.syncthing.settings.devices` in `syncthing-fprice.nix`.
3. Add the device name to the relevant folder's `devices` list.
4. Run `rebuild` — `syncthing-init` will push the config automatically.

## Non suite (audio mixer / timeline)

`non-mixer-xt` and `non-timeline-xt` ([Stazed](https://github.com/Stazed)'s actively maintained reboots of the original Non suite) are custom-packaged in `config/packages/`, since neither is in nixpkgs — only the unmaintained original `non` (last updated 2021) is. They're built from source via `cmake`, pulling in the `nonlib-xt` and `non-FL` submodules as separate `fetchFromGitHub` sources rather than via git submodules, so the ~24 MB Steinberg VST3 SDK submodule can be skipped entirely (`non-mixer-xt` is built with `-DEnableVST3Support=OFF`; LV2, CLAP, VST2, and LADSPA plugin support are unaffected). Both are built with `-DNativeOptimizations=ON` (`-march=native -mtune=native`) — safe since they're built per-host rather than distributed via a shared binary cache.

There's no maintained "XT" fork of `non-sequencer` or `jackpatch`, so those two are dropped rather than kept on the stale 2021 build.

Both packages are registered in the `flake.nix` overlay and wired up for `fprice` on **daw and fwork only**, via `config/home-manager/non-fprice.nix`. That module wraps every binary (`non-mixer-xt`, `midi-mapper-xt`, `nmxt-plugin-scan`, `nmxt-patch`, `non-timeline-xt`) to link against PipeWire's JACK library instead of real JACK, matching how Ardour/Carla/Guitarix are wrapped elsewhere in this config.

`fwork` also sets `powerManagement.cpuFreqGovernor = "performance"` directly in `flake.nix` and disables `power-profiles-daemon` (desktop, no battery — PPD otherwise fights the static governor and resets it back to "balanced" on every boot, which causes CPU P-state ramp-up latency and JACK xruns under sudden RT load).

The LV2/LADSPA/VST3 plugin bundle (`calf`, `caps`, `guitarix`, `ladspaPlugins`, `lsp-plugins`, `sfizz-ui`, `x42-plugins`, `dragonfly-reverb`, `zam-plugins`, `volumepanningstereo-lv2` — defined as `audioPlugins` in `etc/nixos/configuration.nix`) is rebuilt from source with `-march=native -mtune=native` rather than pulled as prebuilt binaries, trading the binary cache for CPU-specific codegen on the DSP-heavy hot paths. Safe since every host builds its own config locally. `volumepanningstereo-lv2` already hardcodes `-march=native` in its upstream Makefile; the rest are pinned via a `nativeOpt` overlay helper.

## Recording mode (daw)

Normally daw's power follows the charger: full performance when plugged in, power saving on battery. A tray icon (`config/packages/power-mode-tray.py`, set up in `config/modules/daw-power.nix`) turns recording mode on and off with a click:

| Icon | Recording | Audio apps | Power |
|---|---|---|---|
| grey ring | off (default) | stopped | follows the charger |
| red dot | on | running | full, even if the charger is pulled |

The icon follows `audio-apps.target`, so `audio-on` and `audio-off` in a terminal do the same as a click. Connecting or pulling the charger never starts or stops the audio apps. Hover over the icon, or run `tlpctl get`, to see the current power profile.

## Virtualisation (KVM/QEMU)

`libvirtd`, `virt-manager`, and `qemu` are enabled on **fwork only**, via `config/modules/virtualisation.nix`. The `fprice` user is added to the `libvirtd` group.

After a rebuild that adds this for the first time, log out and back in (or `newgrp libvirtd`) before using virt-manager.

## Media Calendar Manager

Two systemd services run the `media-calendar-manager` Axum webapp on `fwork` (`config/modules/media-calendar-manager.nix`): `media-calendar-manager` (prod, port 443) and `media-calendar-manager-dev` (dev, port 8443), each against its own checkout and Postgres database. Neither is Nix-packaged — the service execs `target/release/media-calendar-manager` from a normal `cargo build --release` in each checkout, so a rebuild there (not a `rebuild` of this flake) is how a code or migration change gets deployed.

Migrations are embedded into the binary at compile time via `sqlx::migrate!()`, so adding a migration requires rebuilding before restarting — restarting alone will keep running the old, already-compiled migration set.

To deploy a change:
```bash
# prod
cd ~/Documents/Personal/personal_repo/media-calendar-manager
cargo build --release
sudo systemctl restart media-calendar-manager.service

# dev
cd ~/Documents/Personal/personal_repo/media-calendar-manager-dev
cargo build --release
sudo systemctl restart media-calendar-manager-dev.service
```

Check status and logs:
```bash
systemctl status media-calendar-manager.service media-calendar-manager-dev.service
journalctl -u media-calendar-manager.service -u media-calendar-manager-dev.service -f
```

Each checkout's `.env` (used for running `sqlx migrate run`/`sqlx-cli` by hand, and for the `sqlx` compile-time query macros) points at the same Unix socket the systemd service uses (`postgres:///<dbname>?host=/run/postgresql`), not a superuser TCP connection — running migrations as the `postgres` superuser instead left tables owned by `postgres`, which the service's unprivileged role then couldn't read or write. Postgres only listens on the socket (`enableTCPIP = false`), so running `sqlx-cli` by hand needs the matching OS user: `sudo -u media_calendar_manager <cmd>` (prod) or `sudo -u media_calendar_manager_dev <cmd>` (dev).

### Collation version mismatch warning

After a glibc update (i.e. a `nixpkgs` bump), the services log `WARN sqlx::postgres::notice: database "<db>" has a collation version mismatch`. glibc changed its text sort order, so indexes on text columns may be ordered under the old rules. Every database on the server is affected, not just the one in the warning. Rebuild the indexes and then record the new version, as the `postgres` superuser:

```bash
for db in $(sudo -u postgres psql -Atc "select datname from pg_database where datallowconn"); do
  echo "== $db"
  sudo -u postgres psql -d "$db" -c "REINDEX DATABASE \"$db\"" \
                                 -c "ALTER DATABASE \"$db\" REFRESH COLLATION VERSION"
done
```

`REINDEX DATABASE` blocks writes to each table while it rebuilds that table's indexes, so run it when nothing is writing to prod. No service restart is needed. To verify, both version columns should match on every row:

```bash
sudo -u postgres psql -Atc "select datname, datcollversion, pg_database_collation_actual_version(oid) from pg_database"
```

The `relation ... already exists, skipping` lines logged next to that warning are normal notices from the migration and session-store setup, not problems.

## Updating inputs

```bash
nix flake update          # update all inputs
nix flake update nixpkgs  # update only nixpkgs
nix flake update claude-desktop  # update only Claude Desktop (fwork)
sudo nixos-rebuild boot --flake /etc/nixos#<hostname>   # then reboot to apply
```
