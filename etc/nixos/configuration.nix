# vim: set ts=2 sw=2 et:
# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{
  config,
  pkgs,
  lib,
  ...
}:

let
  # Forces a from-source rebuild (losing the binary cache for these) so the
  # DSP code gets -march=native/-mtune=native. Safe here since every host
  # builds its own config locally rather than fetching a shared substitute.
  #
  # Packages on newer nixpkgs (e.g. lsp-plugins) set these via the structured
  # `env` attrset instead of as plain derivation attributes; mkDerivation
  # errors if the same var ends up defined both ways, so match whichever
  # mechanism each package already uses.
  nativeOpt =
    pkg:
    pkg.overrideAttrs (
      old:
      if old ? env then
        {
          env = old.env // {
            NIX_CFLAGS_COMPILE = "${old.env.NIX_CFLAGS_COMPILE or ""} -march=native -mtune=native";
            NIX_CXXFLAGS_COMPILE = "${old.env.NIX_CXXFLAGS_COMPILE or ""} -march=native -mtune=native";
          };
        }
      else
        {
          NIX_CFLAGS_COMPILE = "${old.NIX_CFLAGS_COMPILE or ""} -march=native -mtune=native";
          NIX_CXXFLAGS_COMPILE = "${old.NIX_CXXFLAGS_COMPILE or ""} -march=native -mtune=native";
        }
    );

  # daw/fwork only: tprice/eric have no DAW use, so skip rebuilding (and
  # losing the binary cache for) this whole plugin set on hosts that will
  # never load them.
  isAudioHost = builtins.elem config.networking.hostName [
    "daw"
    "fwork"
  ];

  audioPlugins =
    if isAudioHost then
      [
        (nativeOpt pkgs.calf)
        (nativeOpt pkgs.caps)
        (nativeOpt pkgs.guitarix)
        (nativeOpt pkgs.ladspaPlugins) # Steve Harris SWH plugins (fast_lookahead_limiter, etc.)
        (nativeOpt pkgs.lsp-plugins)
        (nativeOpt pkgs.sfizz-ui)
        (nativeOpt pkgs.x42-plugins)
        (nativeOpt pkgs.dragonfly-reverb)
        pkgs.volumepanningstereo-lv2 # already built per-host with -march=native in its own Makefile
        (nativeOpt pkgs.zam-plugins) # ZamCompX2-ladspa
        (nativeOpt pkgs.tone3000-plugin) # NAM-based amp/cab sim, LV2+VST3 (+CLAP, unused by this list)
      ]
    else
      [ ];

  # This config is shared across every host (daw, fwork, tprice, eric), but
  # each host's graphical session belongs to a different primary user.
  autorandrPrimaryUser =
    if config.networking.hostName == "tprice" then
      "tprice"
    else if config.networking.hostName == "eric" then
      "eric"
    else
      "fprice";
in

{
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
  ];

  boot = {
    # Bootloader.
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;

    # mkDefault: on daw/fwork, musnix.kernel.realtime (config/modules/musnix-audio.nix)
    # overrides this with a PREEMPT_RT build of the same kernel branch.
    kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;

    # threadirqs: force all IRQ handlers into schedulable threads so the RT
    # audio thread can preempt them.  nosoftlockup silences the watchdog that
    # would otherwise fire on long-running RT bursts.
    kernelParams = [
      "threadirqs"
      "nosoftlockup"
    ];

    # Bridge raw USB MIDI devices into the ALSA sequencer so rtmidi-based apps
    # (midisnoop, etc.) can subscribe and receive events, not just enumerate port names.
    kernelModules = [ "snd-seq-midi" ];

    # Remove the 95 % CPU-time cap on SCHED_FIFO/SCHED_RR tasks.  On a
    # dedicated DAW there is no reason to throttle RT threads.
    kernel.sysctl = {
      "kernel.sched_rt_runtime_us" = -1;
      # Keep swap out of the hot path; 10 means "swap only under real pressure".
      # mkDefault: musnix (daw/fwork) sets this plainly to the same value and
      # should be the authority there; this is just the value for tprice/eric,
      # which don't import musnix.
      "vm.swappiness" = lib.mkDefault 10;
      # Reduce how aggressively the kernel flushes dirty pages — large flushes
      # cause latency spikes while the disk is busy.
      "vm.dirty_background_ratio" = 20;
      "vm.dirty_ratio" = 40;
      # Allow unprivileged perf usage for latency profiling tools.
      "kernel.perf_event_paranoid" = 1;
    };
  };

  networking = {
    hostName = "daw"; # Define your hostname.
    # wireless.enable = true;  # Enables wireless support via wpa_supplicant.

    # Configure network proxy if necessary
    # proxy.default = "http://user:password@proxy:port/";
    # proxy.noProxy = "127.0.0.1,localhost,internal.domain";

    # Enable networking
    networkmanager.enable = true;

    firewall = {
      trustedInterfaces = [ "tailscale0" ];
      allowedUDPPorts = [ config.services.tailscale.port ];
    };
    # Open ports in the firewall.
    # firewall.allowedTCPPorts = [ 22 ];
    # firewall.allowedUDPPorts = [ ... ];
    # Or disable the firewall altogether.
    # firewall.enable = false;
  };

  # Set your time zone.
  time.timeZone = "America/Toronto";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_CA.UTF-8";

  # Configure console keymap
  console.keyMap = "dvorak";

  services = {
    # Use systemd-resolved for DNS. When resolved is running, tailscaled uses its
    # D-Bus API to register MagicDNS per-interface rather than overwriting
    # /etc/resolv.conf entirely. This keeps the local router DNS as a fallback so
    # DNS doesn't break when Tailscale's MagicDNS has issues.
    resolved = {
      enable = true;
      settings.Resolve = {
        DNSSEC = "allow-downgrade";
        FallbackDNS = "1.1.1.1 9.9.9.9";
      };
    };

    # Time synchronization via chrony (replaces systemd-timesyncd).
    chrony.enable = true;

    # Enable the X11 windowing system.
    # You can disable this if you're only using the Wayland session.
    xserver = {
      enable = true;

      # XMonad window manager (available alongside KDE in the SDDM session chooser)
      windowManager.xmonad = {
        enable = true;
        enableContribAndExtras = true;
        extraPackages = hpkgs: [ hpkgs.hostname ];
      };

      # Unlock KWallet with the login password in non-Plasma X sessions
      # (XMonad), for every user.
      #
      # At SDDM login pam_kwallet5 (security.pam.services.sddm.kwallet below)
      # derives the wallet key from the password and starts ksecretd with it,
      # but ksecretd then blocks until pam_kwallet_init hands it the session
      # environment over $PAM_KWALLET5_LOGIN. Plasma does that itself with
      # plasma-kwallet-pam.service; XMonad has nothing, so we do it here.
      #
      # This runs in the X session wrapper, before the window manager or any
      # autostart (Chrome) exists, with the PAM environment still in hand.
      # We then wait (at most 10 s) for that ksecretd to own the Secret
      # Service bus name, so no app can D-Bus-activate a second, password-less
      # ksecretd first -- that second instance is what pops the password
      # prompt. Once the name is owned the wallet is already open: ksecretd
      # opens it before it starts answering D-Bus calls.
      displayManager.sessionCommands = ''
        case "''${XDG_CURRENT_DESKTOP:-}" in
          *KDE*) ;;
          *)
            if [ -n "''${PAM_KWALLET5_LOGIN:-}" ]; then
              ${pkgs.coreutils}/bin/timeout 5 \
                ${pkgs.kdePackages.kwallet-pam}/libexec/pam_kwallet_init || true
              for _i in $(${pkgs.coreutils}/bin/seq 50); do
                ${pkgs.systemd}/bin/busctl --user call org.freedesktop.DBus \
                  /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner \
                  s org.kde.secretservicecompat 2>/dev/null \
                  | ${pkgs.gnugrep}/bin/grep -q true && break
                ${pkgs.coreutils}/bin/sleep 0.2
              done
              unset _i
            fi
            ;;
        esac
      '';

      # Configure keymap in X11 with two groups: dvorak (default) and QWERTY
      xkb = {
        layout = "us,us";
        variant = "dvorak,";
      };
    };

    # Enable the KDE Plasma Desktop Environment.
    displayManager.sddm.enable = true;
    displayManager.sddm.settings.General.Numlock = "on";
    desktopManager.plasma6.enable = true;

    # Pre-select XMonad in SDDM's session chooser. SDDM remembers the last
    # session by its .desktop path, which changes on a rebuild, so without a
    # default it fell back to Plasma after every nixos-rebuild.
    displayManager.defaultSession = "none+xmonad";

    # Enable CUPS to print documents.
    printing.enable = true;

    # cups-browsed auto-creates a queue for each Bonjour/mDNS-discovered printer, which
    # come and go on this network -- DefaultOptions applies to every queue it creates from
    # here on, but (per its own man page) never retroactively to ones it already made, so
    # existing queues still need lpadmin by hand once. cupsPrintQuality is the generic CUPS
    # "print quality" knob (Draft/Normal/High); PPD-specific resolution option names vary
    # too much by driver to set more precisely than this across arbitrary printers.
    printing.browsedConf = ''
      DefaultOptions cupsPrintQuality=High
    '';

    # Avahi (mDNS) — required for scanner auto-discovery on the local network
    avahi = {
      enable = true;
      nssmdns4 = true;
      # 26.11 moved these under settings; same effect as the old
      # publish.enable + publish.userServices (which also set addresses).
      settings.publish = {
        disable-publishing = false;
        disable-user-service-publishing = false; # allows apps like TouchOSC to advertise services
        publish-addresses = true;
      };
    };

    blueman.enable = true;

    # Enable sound with pipewire.
    pulseaudio.enable = false;
    # UMC404HD-specific filter-chain/EQ/combine-stream config moved to
    # config/modules/umc404hd-pipewire.nix (daw/fwork only, imported in
    # flake.nix); this is just the baseline every host needs.
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      # No jack.enable: it's deprecated in 26.11 (global LD_LIBRARY_PATH).
      # JACK apps are wrapped individually instead (withPipewireJack in
      # config/home-manager/fprice/packages.nix, plus the non-*/guitarix/
      # midisnoop/tone3000 wrappers); `pw-jack <app>` covers anything else.
    };

    # Enable touchpad support (enabled default in most desktopManager).
    # xserver.libinput.enable = true;
    libinput.touchpad.disableWhileTyping = true;

    # Enable the OpenSSH daemon.
    openssh = {
      enable = true;
      openFirewall = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
      };
      # Allow password auth from Tailscale (100.64.0.0/10) only.
      # Tailscale account access is the first factor; SSH password is the second.
      # KbdInteractiveAuthentication is intentionally excluded: JuiceSSH (Trilead
      # SSH2) hangs on PAM challenge-response and times out. Plain password auth
      # sends the credential directly to PAM without a conversation loop.
      extraConfig = ''
        Match Address 100.64.0.0/10
          PasswordAuthentication yes
      '';
    };

    # ── keyd (keyboard remapping) ───────────────────────────────────────────────
    keyd = {
      enable = true;
      keyboards = {
        default = {
          ids = [
            "*"
            "-047d:1020"
          ];
          settings = {
            main = {
              capslock = "overload(ctrl_vim, esc)";
              "meta.c" = "C-c";
              "meta.v" = "C-v";
              "meta.x" = "C-x";
              "meta.a" = "C-a";
              # ISO key beside daw's left shift; was unmapped (typed as a
              # normal key). layer(shift) rather than aliasing to leftshift
              # directly, per keyd's own warning, so it composes with the
              # leftshift/rightshift capslock-timeout overloads below.
              "102nd" = "layer(shift)";
            };
            fkey_remap = {
              f1 = "f13";
              f2 = "f14";
              f3 = "f15";
              f4 = "f16";
              f5 = "f17";
              f6 = "f18";
              f7 = "f19";
              f8 = "f20";
              f9 = "f21";
              f10 = "f22";
              f11 = "f23";
              f12 = "macro(S-f23)";
            };
            "ctrl_vim:C" = {
              space = "toggle(fkey_remap)";
            };
            shift = {
              leftshift = "timeout(leftshift, 1000, capslock)";
              rightshift = "timeout(rightshift, 1000, capslock)";
            };
          };
        };
        "12keymini" = {
          ids = [ "1189:8890" ];
          settings = {
            main = {
              f1 = "f13";
              f2 = "f14";
              f3 = "f15";
              f4 = "f16";
              f5 = "f17";
              f6 = "f18";
              f7 = "f19";
              f8 = "f20";
              f9 = "f21";
              f10 = "f22";
              f11 = "f23";
              f12 = "macro(S-f23)";
            };
          };
        };
        staplesmini = {
          ids = [ "1c4f:0002" ];
          settings = { };
        };
      };
    };

    # Autorandr — triggers autorandr on display hotplug via udev
    autorandr.enable = true;

    # Tailscale
    tailscale = {
      enable = true;
      useRoutingFeatures = "client";
    };

    # Power button → clean shutdown
    logind.settings.Login.HandlePowerKey = "poweroff";
  };

  hardware = {
    # Network scanning via SANE + airscan (eSCL / AirScan / WSD)
    sane.enable = true;
    sane.extraBackends = [ pkgs.sane-airscan ];

    # GPU — AMD Navi 10 (gfx1010). clr provides the libraries; clr.icd installs
    # the vendor ICD file into /run/opengl-driver/etc/OpenCL/vendors/ so the
    # ICD loader can discover the driver.
    graphics.extraPackages = with pkgs; [
      rocmPackages.clr
      rocmPackages.clr.icd
    ];

    # Bluetooth
    bluetooth.enable = true;
    bluetooth.powerOnBoot = true;
  };

  security = {
    rtkit.enable = true;

    pam = {
      loginLimits = [
        {
          domain = "@audio";
          item = "memlock";
          type = "-";
          value = "unlimited";
        }
        {
          domain = "@audio";
          item = "rtprio";
          type = "-";
          value = "99";
        }
        {
          domain = "@audio";
          item = "nofile";
          type = "soft";
          value = "99999";
        }
        {
          domain = "@audio";
          item = "nofile";
          type = "hard";
          value = "99999";
        }
      ];

      services = {
        # pam_unix is required in the sshd auth stack for password auth to work.
        # NixOS defaults to pam_deny when PasswordAuthentication is globally disabled.
        sshd.unixAuth = lib.mkForce true;

        # PAM service for KDE screen locker (kscreenlocker_greet uses service name "kde")
        kde.enable = true;

        # xscreensaver needs a SUID wrapper and /etc/pam.d/xscreensaver to authenticate.
        # programs.xscreensaver.enable gives us the sonar SUID wrapper and package.
        # We also need xscreensaver-auth as SUID root and its own PAM service.
        xscreensaver.enable = true;

        # Unlock KWallet automatically on SDDM login (applies to all users).
        # Needs a wallet named "kdewallet" (classic Blowfish) whose password
        # is the login password. In XMonad the hand-off to ksecretd is done
        # by services.xserver.displayManager.sessionCommands above.
        sddm.kwallet = {
          enable = true;
          package = pkgs.kdePackages.kwallet-pam;
        };
      };
    };

    # Allow any local user to power off regardless of which VT is active.
    polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if ((action.id === "org.freedesktop.login1.power-off" ||
             action.id === "org.freedesktop.login1.power-off-multiple-sessions") &&
            subject.local) {
          return polkit.Result.YES;
        }
      });
    '';

    # xscreensaver's SUID wrapper and PAM service need a root-owned SUID
    # binary; see programs.xscreensaver.enable below.
    wrappers.xscreensaver-auth = {
      setuid = true;
      owner = "root";
      group = "root";
      source = "${pkgs.xscreensaver}/libexec/xscreensaver/xscreensaver-auth";
    };
  };

  # mkForce: nixpkgs' own nixos/modules/config/shells-environment.nix sets
  # plain-priority defaults for these same names (generic profile-dir search
  # paths), which conflicted with the assignment below once musnix's own
  # environment.sessionVariables entries forced strict evaluation of the
  # merged environment (this conflict predates musnix and is unrelated to
  # it — musnix sets these under sessionVariables, a different option, with
  # mkDefault). Our native-optimized plugin set should always win here.
  environment = {
    variables = {
      LV2_PATH = lib.mkForce (lib.makeSearchPath "lib/lv2" audioPlugins);
      LADSPA_PATH = lib.mkForce (lib.makeSearchPath "lib/ladspa" audioPlugins);
      VST3_PATH = lib.mkForce (lib.makeSearchPath "lib/vst3" audioPlugins);
    };

    # List packages installed in system profile. To search, run:
    # $ nix search wget
    systemPackages = with pkgs; [
      #  vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
      #  wget
      neovim
      git
      gh
      keychain
      picom
      eza
      psmisc
      pciutils # lspci
      usbutils # lsusb
      simple-scan
      flameshot
      alsa-utils
      numlockx
      zip
      unzip
    ];

    # ── midi-daemon ─────────────────────────────────────────────────────────────
    # Config/routes deployed system-wide; the daemon itself now runs as a
    # systemd --user service (see non-fprice.nix) so it can be ordered after
    # non-mixer-xt, which only exists once fprice's graphical session starts.
    # daw/fwork only: tprice/eric never run midi-daemon.
    etc = lib.mkIf isAudioHost {
      "midi-daemon".source = ./files/midi-daemon;
    };
  };

  programs = {
    # Enable ZSH
    zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestions.enable = true;
      syntaxHighlighting.enable = true;
      shellAliases = {
        ls = "eza";
        ll = "eza -la";
        lt = "eza --tree";
        update-nixos = "sudo nixos-rebuild boot --flake /etc/nixos#${config.networking.hostName}";
      };
      histSize = 100000;
    };

    # System-wide (not per-user home-manager): covers accounts without a
    # home-manager profile on a given host, e.g. fprice logging into the
    # tprice/eric laptops, where only tprice/eric's home-manager profile is
    # wired up.
    zoxide = {
      enable = true;
      enableZshIntegration = true;
    };

    # Install firefox.
    firefox.enable = true;

    # Some programs need SUID wrappers, can be configured further or are
    # started in user sessions.
    mtr.enable = true;
    gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
    };

    # Enable libopenraw GDK Pixbuf loader so tumbler/pcmanfm can thumbnail RAW files (.cr2, etc.)
    gdk-pixbuf.modulePackages = [ pkgs.libopenraw ];

    # xscreensaver needs a SUID wrapper and /etc/pam.d/xscreensaver to authenticate.
    # security.wrappers.xscreensaver-auth and security.pam.services.xscreensaver
    # above provide the rest of that setup.
    xscreensaver.enable = true;
    # 26.11's new security.wrappers integrity check refuses non-ELF wrapper
    # targets, and nixpkgs' own sonar wrapper is a shell script (fakeroot),
    # so it fails the whole system build. The sonar hack still runs without
    # it, just with simulated pings instead of real ICMP ones.
    xscreensaver.sonar.enable = lib.mkForce false;
  };

  # Define a user account. Don’t forget to set a password with ‘passwd’.
  users.users = {
    "tprice" = {
      isNormalUser = true;
      description = "Tamara Price";
      shell = pkgs.zsh;
      extraGroups = [
        "networkmanager"
        "audio"
        "scanner"
        "lp"
      ];
    };

    "eric" = {
      isNormalUser = true;
      description = "Eric MacDonald";
      shell = pkgs.zsh;
      extraGroups = [
        "networkmanager"
        "audio"
      ];
      hashedPassword = "$y$j9T$05tWRp6MgavEVRBqtKdb9/$6XnVZyqOWOA7OiQHYLzEDtq1yHRamP0mMxWaO5o/mx1";
    };

    "fprice" = {
      isNormalUser = true;
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP4eQjR+UTyw5EC13J/7o8M5XGhiQaha6wx/HyfFzW2l rprice@pricemail.ca"
      ];
      description = "Frederick Price";
      shell = pkgs.zsh;
      # update-users-groups.pl unconditionally chmods the home directory to homeMode on
      # every switch, and chmod() on a path with a POSIX ACL (set for
      # media-calendar-manager's traversal grant, config/modules/media-calendar-manager.nix)
      # always resets the ACL *mask* to match the new mode's group bits -- the default
      # 0700 kept collapsing it back to `---`, silently disabling that grant on every
      # switch. 0710 makes that same chmod land on the mask value (--x) the grant actually
      # needs. Only touches the ACL mask, not the real "group::" entry (stays `---`), so
      # this grants nothing new to anyone actually in the users group (tprice).
      homeMode = "0710";
      extraGroups = [
        "networkmanager"
        "wheel"
        "audio"
        "scanner"
        "lp"
      ];
      packages = with pkgs; [
        kdePackages.kate
        #  thunderbird
      ];
    };
  };

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  systemd = {
    # --batch mode has a race condition (ProcessLookupError) in 1.15; delegate to
    # the user service instead so autorandr runs in the session of whoever
    # actually logs into this host.
    services.autorandr.serviceConfig.ExecStart = lib.mkForce "${pkgs.systemd}/bin/systemctl --machine=${autorandrPrimaryUser}@.host --user start autorandr.service";

    # The NixOS drop-in adds After=NetworkManager-wait-online.service but not
    # Wants=, so systemd never activates it and tailscaled races ahead of DHCP.
    # Adding Wants=network-online.target pulls NM-wait-online into the dependency
    # chain, ensuring a lease exists before tailscaled starts.
    services.tailscaled = {
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
    };

    # Disable automatic hibernation
    sleep.settings = {
      Sleep = {
        # Allows you to still run manual hibernation commands
        AllowHibernation = "yes";
        AllowHybridSleep = "no";
        AllowSuspendThenHibernate = "no";
      };
    };
  };

  # Enable flakes
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    # Limit parallel builds to avoid OOM SIGKILL during compilation.
    max-jobs = 2;
    cores = 2;
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "26.05"; # Did you read the comment?
}
