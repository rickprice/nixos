{
  description = "NixOS configuration for daw, fwork, tprice, eric, and eric2";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    musnix = {
      url = "github:musnix/musnix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    claude-desktop = {
      url = "github:aaddrick/claude-desktop-debian";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      plasma-manager,
      disko,
      musnix,
      claude-desktop,
      ...
    }:
    let
      commonModules = [
        ./etc/nixos/configuration.nix
        home-manager.nixosModules.home-manager
        {
          nixpkgs.overlays = [
            (final: prev: {
              midisnoop = prev.qt5.callPackage ./config/packages/midisnoop.nix { };
              non-mixer-xt = prev.callPackage ./config/packages/non-mixer-xt.nix { };
              non-timeline-xt = prev.callPackage ./config/packages/non-timeline-xt.nix { };
              protokol = prev.callPackage ./config/packages/protokol.nix { };
              midi-daemon = prev.callPackage ./config/packages/midi-daemon.nix { };
              mermaid-rs-renderer = prev.callPackage ./config/packages/mermaid-rs-renderer.nix { };
              midi-auto-connector = prev.callPackage ./config/packages/midi-auto-connector.nix { };
              volumepanningstereo-lv2 = prev.callPackage ./config/packages/volumepanningstereo-lv2.nix { };
              name-time-period = prev.callPackage ./config/packages/name-time-period.nix { };
              images-matching-subdirectories =
                prev.callPackage ./config/packages/images-matching-subdirectories.nix
                  { };
              background-picker = prev.callPackage ./config/packages/background-picker.nix { };
              md-to-svg = prev.callPackage ./config/packages/md-to-svg.nix { };
              markdown-timesheet = prev.callPackage ./config/packages/markdown-timesheet.nix { };
              darktable-import-xmp = prev.callPackage ./config/packages/darktable-import-xmp.nix { };
              label-qr-gui = prev.callPackage ./config/packages/label-qr-gui.nix { };
              photo-splitter = prev.callPackage ./config/packages/photo-splitter.nix { };
              csvargs = prev.callPackage ./config/packages/csvargs.nix { };
              midi-staff-trainer = prev.callPackage ./config/packages/midi-staff-trainer.nix { };
              guitarix-wrapped = prev.callPackage ./config/packages/guitarix-wrapped.nix { };
              inappropriate-video-handler =
                prev.callPackage ./config/packages/inappropriate-video-handler.nix
                  { };
              power-mode-tray = prev.callPackage ./config/packages/power-mode-tray.nix { };
              touchpad-toggle-daemon = prev.callPackage ./config/packages/touchpad-toggle-daemon.nix { };
              tone3000-plugin = prev.callPackage ./config/packages/tone3000-plugin.nix { };
              # Hexler's 1.5.4.269 release isn't in nixpkgs yet (nixos-26.05 is
              # still pinned to 1.4.9.248); override straight to the new .deb.
              # All hosts in this flake are x86_64-linux, so only that arch is
              # fetched (see upstream pkgs/by-name/to/touchosc/package.nix for
              # the aarch64/armv7l variants if that ever changes).
              touchosc = prev.touchosc.overrideAttrs (_: rec {
                version = "1.5.4.269";
                src = prev.fetchurl {
                  url = "https://hexler.net/pub/touchosc/touchosc-${version}-linux-x64.deb";
                  hash = "sha256-H/8CL+6+HfDrAwc34D16tJG9uCQE5h9oTsF5qYsC3gc=";
                };
              });
              # Patch jobviewer.py to treat implicitclass:// as a remote printer scheme
              # so "Document printed" notifications are sent for auto-discovered printers.
              system-config-printer = prev.system-config-printer.overrideAttrs (oldAttrs: {
                postPatch = (oldAttrs.postPatch or "") + ''
                  substituteInPlace jobviewer.py \
                    --replace-fail "if scheme not in ['socket', 'ipp', 'http', 'smb']:" \
                                   "if scheme not in ['socket', 'ipp', 'ipps', 'http', 'smb', 'implicitclass']:"
                '';
              });
            })
          ];
        }
        {
          # Only useGlobalPkgs/useUserPackages/sharedModules here -- `users`
          # is set per-host below (daw/fwork, tprice, eric/eric2) so each host's
          # closure only builds its own user's home-manager profile, not
          # every other host's user as well.
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            sharedModules = [
              plasma-manager.homeModules.plasma-manager
            ];
          };
        }
      ];
      mkHost =
        hostname: diskModule: extraModules:
        nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          modules =
            commonModules
            ++ [
              disko.nixosModules.disko
              diskModule
              ({ lib, ... }: {
                networking.hostName = lib.mkForce hostname;
                services.xserver.xkb.layout = lib.mkForce "us";
                services.xserver.xkb.variant = lib.mkForce "";
                console.keyMap = lib.mkForce "us";
              })
            ]
            ++ extraModules;
        };
      mkDvorakHost =
        hostname: diskModule: extraModules:
        nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          modules =
            commonModules
            ++ [
              disko.nixosModules.disko
              diskModule
              ({ lib, ... }: { networking.hostName = lib.mkForce hostname; })
            ]
            ++ extraModules;
        };
    in
    {
      nixosConfigurations = {
        daw = nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          modules = commonModules ++ [
            disko.nixosModules.disko
            ./config/disko/encrypted.nix
            ./config/modules/umc404hd-udev.nix
            ./config/modules/umc404hd-pipewire.nix
            ./config/modules/zoom-h6-pipewire.nix
            ./config/modules/compressed-output.nix
            (import ./config/modules/onepassword.nix "fprice")
            musnix.nixosModules.musnix
            ./config/modules/musnix-audio.nix
            { home-manager.users.fprice = import ./config/home-manager/home.nix; }
            { home-manager.users.fprice = import ./config/home-manager/non-fprice.nix; }
            # 9000: midi-daemon OSC (non-fprice.nix systemd --user service); only
            # needed where that service actually runs.
            { networking.firewall.allowedUDPPorts = [ 9000 ]; }
            ({ lib, ... }: {
              # Audio/MIDI apps (Non-Mixer-XT, midi-daemon, Guitarix, ...) don't
              # start at login on daw: audio-apps.target is left disabled here.
              # Start them with `audio-on` (systemctl --user start
              # audio-apps.target). PipeWire itself still starts as normal.
              home-manager.users.fprice.systemd.user.targets.audio-apps.Install.WantedBy = lib.mkForce [ ];
            })
            ./config/modules/daw-power.nix
            ./config/modules/lid-hibernate.nix
            ./config/modules/intel-video.nix
            {
              # daw (IdeaPad 3 15ITL6, Tiger Lake) has Intel VMD enabled in the
              # BIOS, which puts the NVMe drive behind the VMD controller. The
              # installer loads `vmd` itself, but without it in the initrd the
              # disk never appears and boot times out waiting for
              # /dev/disk/by-partlabel/disk-main-luks.
              boot.initrd.availableKernelModules = [ "vmd" ];
            }
            {
              # i915 depends on !PREEMPT_RT, so musnix's RT kernel (built with
              # ignoreConfigErrors) silently leaves it out and daw's Iris Xe
              # (Tiger Lake, 8086:9a49) had no GPU driver: no DRI3, software
              # rendering only. xe supports Tiger Lake but only when forced.
              boot.kernelParams = [
                "xe.force_probe=9a49"
                "i915.force_probe=!9a49"
              ];
            }
            (
              { pkgs, ... }:
              {
                # daw is a laptop but shares fprice's home-manager config with
                # fwork (a desktop with no battery), so the battery tray icon is
                # added here rather than in tray-applets.nix. Same cbatticon
                # service as tprice and eric; it docks into stalonetray.
                home-manager.users.fprice.systemd.user.services.cbatticon = {
                  Unit = {
                    Description = "Battery status tray icon";
                    After = [
                      "graphical-session.target"
                      "stalonetray.service"
                    ];
                    PartOf = [ "graphical-session.target" ];
                    StartLimitIntervalSec = 60;
                    StartLimitBurst = 5;
                  };
                  Service = {
                    Type = "simple";
                    ExecStart = "${pkgs.cbatticon}/bin/cbatticon";
                    Restart = "on-failure";
                    RestartSec = 5;
                    RestartSteps = 4;
                    RestartMaxDelaySec = "32s";
                    TimeoutStopSec = 10;
                  };
                  Install.WantedBy = [ "graphical-session.target" ];
                };
              }
            )
            {
              # daw's built-in touchpad: natural (reversed) two-finger scrolling,
              # no tap-to-click (tapping = false also disables tap-and-drag, i.e.
              # double-tap), and ignore taps/motion while typing. disableWhileTyping is also
              # set for every host in configuration.nix; it's restated here so
              # daw's touchpad settings live in one place. These are X11
              # (xserver libinput) settings, so they cover the XMonad session;
              # Plasma keeps its own per-device touchpad settings.
              services.libinput.touchpad = {
                naturalScrolling = true;
                tapping = false;
                disableWhileTyping = true;
              };
            }
          ];
        };
        fwork = mkDvorakHost "fwork" ./config/disko/encrypted.nix [
          ./config/modules/umc404hd-udev.nix
          ./config/modules/umc404hd-pipewire.nix
          ./config/modules/zoom-h6-pipewire.nix
          ./config/modules/syncthing.nix
          ./config/modules/virtualisation.nix
          ./config/modules/fan-control.nix
          ./config/modules/postgresql.nix
          ./config/modules/tailscale-cert.nix
          ./config/modules/media-calendar-manager.nix
          (import ./config/modules/claude-desktop.nix claude-desktop)
          # sqlx-cli: runs `sqlx migrate run` against the Axum webapp's
          # Postgres schema during development. fwork-only, alongside
          # postgresql.nix above.
          (
            { pkgs, ... }:
            {
              environment.systemPackages = [ pkgs.sqlx-cli ];
            }
          )
          (import ./config/modules/onepassword.nix "fprice")
          musnix.nixosModules.musnix
          ./config/modules/musnix-audio.nix
          { home-manager.users.fprice = import ./config/home-manager/home.nix; }
          { home-manager.users.fprice = import ./config/home-manager/syncthing-fprice.nix; }
          { home-manager.users.fprice = import ./config/home-manager/non-fprice.nix; }
          # 9000: midi-daemon OSC (non-fprice.nix systemd --user service); only
          # needed where that service actually runs.
          { networking.firewall.allowedUDPPorts = [ 9000 ]; }
          {
            # power-profiles-daemon fights musnix's static performance governor,
            # continuously resetting it back to "balanced" after boot. fwork is
            # a desktop with no battery, so there's no power-saving tradeoff to
            # disabling it. (musnix.enable already sets cpuFreqGovernor.)
            services.power-profiles-daemon.enable = false;
          }
        ];
        tprice = mkHost "tprice" ./config/disko/plain.nix [
          ./config/modules/laptop.nix
          ./config/modules/lid-hibernate.nix
          ./config/modules/intel-video.nix
          ./config/modules/tmux.nix
          (import ./config/modules/onepassword.nix "tprice")
          { home-manager.users.tprice = import ./config/home-manager/tprice.nix; }
          {
            # No tap-to-click on tprice's touchpad, same as daw (tapping = false
            # also disables tap-and-drag). X11 xserver libinput setting, so it
            # covers the XMonad session; Plasma keeps its own touchpad settings.
            services.libinput.touchpad.tapping = false;
          }
        ];
        eric = mkHost "eric" ./config/disko/plain.nix [
          ./config/modules/laptop.nix
          ./config/modules/lid-hibernate.nix
          ./config/modules/intel-video.nix
          ./config/modules/tmux.nix
          ./config/modules/minecraft-server.nix
          { home-manager.users.eric = import ./config/home-manager/eric.nix; }
        ];
        # Second laptop that follows eric: it is eric's whole configuration with
        # only the hostname replaced, so every change to eric applies here too.
        # mkOverride 40 beats the mkForce (50) that mkHost sets the name with.
        eric2 = self.nixosConfigurations.eric.extendModules {
          modules = [ ({ lib, ... }: { networking.hostName = lib.mkOverride 40 "eric2"; }) ];
        };
      };
    };
}
