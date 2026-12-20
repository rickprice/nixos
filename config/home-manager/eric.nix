{
  config,
  pkgs,
  lib,
  osConfig,
  ...
}:

{
  # Neovim: same setup as fprice on fwork/daw (minus the LilyPond suite).
  imports = [ ./neovim.nix ];

  home = {
    username = "eric";
    homeDirectory = "/home/eric";
    stateVersion = "26.05";

    # ── Packages ────────────────────────────────────────────────────────────────
    packages = with pkgs; [
      # CLI essentials
      wl-clipboard
      xclip
      ripgrep
      fd
      bat
      eza
      fzf
      jq
      htop
      curl
      wget
      unzip
      tree

      # Dev tools
      git
      gh
      lazygit
      tree-sitter
      prettier

      # File manager
      pcmanfm
      gvfs
      lxmenu-data
      tumbler
      ffmpegthumbnailer

      # Document viewers
      atril
      zathura

      # Diff and merge tool
      meld

      # Media
      mpv
      ffmpeg

      # Internet
      google-chrome

      # XMonad window manager utilities
      arandr
      (feh.override { inherit imlib2Full; })
      dmenu
      xmobar
      wezterm
      dunst
      stalonetray
      xscreensaver
      cbatticon
      polkit_gnome
      pasystray
      xkb-switch
      system-config-printer
      inappropriate-video-handler
    ];

    # ── Environment variables ────────────────────────────────────────────────────
    sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
      PAGER = "bat";
      MANPAGER = "sh -c 'col -bx | bat -l man -p'";
      GDK_DPI_SCALE = "1.3";
      QT_SCALE_FACTOR = "1.3";
    };

    activation = {
      # ── libfm (pcmanfm) ─────────────────────────────────────────────────────────
      libfmThumbnailMax = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        libfm_conf="$HOME/.config/libfm/libfm.conf"
        [ -L "$libfm_conf" ] && rm -f "$libfm_conf"
        mkdir -p "$HOME/.config/libfm"
        if [ -f "$libfm_conf" ] && grep -q "^thumbnail_max=" "$libfm_conf"; then
          sed -i 's/^thumbnail_max=.*/thumbnail_max=102400/' "$libfm_conf"
        elif [ -f "$libfm_conf" ]; then
          sed -i '/^\[config\]/a thumbnail_max=102400' "$libfm_conf"
        else
          printf '[config]\nthumbnail_local=1\nthumbnail_max=102400\n' > "$libfm_conf"
        fi
      '';

      # ── XMonad ───────────────────────────────────────────────────────────────────
      forceXmonadRecompile = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        $DRY_RUN_CMD rm -f "${config.home.homeDirectory}/.cache/xmonad/xmonad-x86_64-linux"
        /run/current-system/sw/bin/xmonad --restart || true
      '';
    };

    file = {
      ".config/xmonad/xmonad.hs".source = ../xmonad/xmonad-eric.hs;
      ".xmobarrc".source = ../xmobar/xmobarrc-eric;

      ".xscreensaver" = {
        force = true;
        text = ''
          timeout:       1:00:00
          cycle:         0:10:00
          lock:          False
          passwdTimeout: 0:00:30
          mode:          blank
          selected:      -1
          fade:          False
          unfade:        False
          dpmsEnabled:   True
          dpmsStandby:   1:00:00
          dpmsSuspend:   1:00:00
          dpmsOff:       1:00:00
        '';
      };
    };
  };

  programs = {
    # ── Shell ───────────────────────────────────────────────────────────────────
    zsh = {
      enable = true;
      enableCompletion = true;
      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;

      shellAliases = {
        ls = "eza";
        ll = "eza -la";
        lt = "eza --tree";
        cat = "bat";
        grep = "rg";

        rebuild = "sudo nixos-rebuild boot --flake /etc/nixos#${osConfig.networking.hostName}";
      };

      history = {
        size = 10000;
        save = 10000;
        ignoreDups = true;
        share = true;
      };

      initContent = ''
        [ -f ~/.ssh/id_ed25519 ] && eval "$(keychain --quiet --noinherit --eval ~/.ssh/id_ed25519)"

        bindkey -v

        bindkey '^R' history-incremental-search-backward

        source ${pkgs.fzf}/share/fzf/key-bindings.zsh
        source ${pkgs.fzf}/share/fzf/completion.zsh
      '';
    };

    # ── ZOxide ──────────────────────────────────────────────────────────────────
    zoxide = {
      enable = true;
      enableZshIntegration = true;
    };

    # ── Prompt ──────────────────────────────────────────────────────────────────
    starship = {
      enable = true;
      enableZshIntegration = true;
      settings = {
        add_newline = true;
        character = {
          success_symbol = "[❯](green)";
          error_symbol = "[❯](red)";
        };
        directory = {
          truncation_length = 3;
          truncate_to_repo = true;
        };
        git_branch = {
          symbol = " ";
        };
        package.disabled = true;
      };
    };

    # ── Git ─────────────────────────────────────────────────────────────────────
    git = {
      enable = true;
      settings = {
        user = {
          name = "Frederick Price";
          email = "fprice@pricemail.ca";
        };
        init.defaultBranch = "main";
        pull.rebase = true;
        core.editor = "nvim";
        alias = {
          st = "status";
          co = "checkout";
          lg = "log --oneline --graph --decorate";
        };
      };
    };

    # ── Terminal multiplexer ─────────────────────────────────────────────────────
    tmux = {
      enable = true;
      shortcut = "a";
      escapeTime = 0;
      historyLimit = 10000;
      terminal = "screen-256color";
      extraConfig = ''
        set -g mouse on
        set -g base-index 1
        # Ctrl-b (tmux's default, and fprice's prefix) works alongside Ctrl-a.
        set -g prefix2 C-b
        bind C-b send-prefix -2
      '';
    };

    # ── Autorandr ────────────────────────────────────────────────────────────────
    autorandr = {
      enable = true;

      hooks.postswitch."05_set_keyboard" = ''
        #! /usr/bin/bash
        setxkbmap -layout us
      '';

      # Add profiles here after running: autorandr --save <profile-name>
    };

    # ── KDE Plasma ───────────────────────────────────────────────────────────────
    plasma = {
      enable = true;

      kscreenlocker = {
        autoLock = true;
        timeout = 120;
      };

      powerdevil.AC = {
        displayBrightness = 40;
        turnOffDisplay.idleTimeout = 3600;
        autoSuspend.action = "nothing";
      };
    };
  };

  xresources.properties = {
    "Xft.dpi" = "125";
  };

  xdg = {
    dataFile."applications/mimeapps.list".force = true;

    mimeApps = {
      enable = true;
      defaultApplications = {
        "image/bmp" = "feh.desktop";
        "image/gif" = "feh.desktop";
        "image/heic" = "feh.desktop";
        "image/jpeg" = "feh.desktop";
        "image/jpg" = "feh.desktop";
        "image/pjpeg" = "feh.desktop";
        "image/png" = "feh.desktop";
        "image/tiff" = "feh.desktop";
        "image/webp" = "feh.desktop";
        "image/x-bmp" = "feh.desktop";
        "image/x-pcx" = "feh.desktop";
        "image/x-png" = "feh.desktop";
        "image/x-portable-anymap" = "feh.desktop";
        "image/x-portable-bitmap" = "feh.desktop";
        "image/x-portable-graymap" = "feh.desktop";
        "image/x-portable-pixmap" = "feh.desktop";
        "image/x-tga" = "feh.desktop";
        "image/x-xbitmap" = "feh.desktop";
        "application/pdf" = "atril.desktop";
        "application/x-bzpdf" = "atril.desktop";
        "application/x-gzpdf" = "atril.desktop";
        "application/x-xzpdf" = "atril.desktop";
      };
    };

    configFile = {
      # ── XDG MIME associations ────────────────────────────────────────────────────
      "mimeapps.list".force = true;

      # ── Wired ────────────────────────────────────────────────────────────────────
      "wired/wired.ron".text = ''
        (
        	max_notifications: 10,
        	timeout: 10000,
        	poll_interval: 16,
        	shortcuts: (
        		notification_interact: 2,
        		notification_close: 1,
        		notification_closeall: 3,
        	),
        	history_length: 100,
        	replacing_resets_timeout: true,
        	min_window_width: 768,
        	layout_blocks: [
        		(
        			name: "root",
        			parent: "",
        			hook: (parent_anchor: TL, self_anchor: TL),
        			offset: (x: 0, y: 48),
        			params: NotificationBlock((
        				monitor: -1,
                        focus_follows: Window,
        				border_width: 3.0,
        				border_rounding: 0.0,
        				gap: (x: 0.0, y: 24.0),
        				background_color: (hex: "#1D1F21"),
        				border_color: (hex: "#66D9EF"),
        				border_color_low: (hex: "#403D3D"),
        				border_color_critical: (hex: "#661512"),
        				notification_hook: (parent_anchor: BL, self_anchor: TL),
        			)),
        		),
        		(
        			name: "image",
        			parent: "summary",
        			hook: (parent_anchor: TL, self_anchor: TR),
        			offset: (x: 0, y: 0),
        			render_criteria: [ HintImage ],
        			params: ImageBlock((
        				image_type: Hint,
        				padding: (left: 0.0, right: 24.0, top: 24.0, bottom: 24.0),
        				rounding: 0.0,
        				scale_width: 144,
        				scale_height: 144,
        				filter_mode: Lanczos3,
        			)),
        		),
        		(
        			name: "summary",
        			parent: "root",
        			offset: (x: 0, y: 0),
        			hook: (parent_anchor: TR, self_anchor: TR),
        			params: TextBlock((
        				text: "%s",
        				padding: (left: 18.0, right: 18.0, top: 18.0, bottom: 12.0),
        				font: "Dejavu Sans 36",
        				color: Color(hex: "#f8f8f2"),
        				markup: Pango,
        				dimensions: (
        					width: (min: 768, max: 768),
        					height: (min: 0, max: 300),
        				),
        				dimensions_image_hint: (
        					width: (min: 600, max: 600),
        					height: (min: 0, max: 300),
        				),
        			)),
        		),
        		(
        			name: "body",
        			parent: "summary",
        			offset: (x: 0, y: 0),
        			hook: (parent_anchor: BL, self_anchor: TL),
        			render_criteria: [ Body ],
        			render_anti_criteria: [ AppName("progress") ],
        			params: ScrollingTextBlock((
        				text: "%b",
        				padding: (left: 18.0, right: 18.0, top: 0.0, bottom: 24.0),
        				font: "DejaVu Sans 36",
        				color: (hex: "#f8f8f2"),
        				markup: Pango,
        				scroll_speed: 0.1,
        				lhs_dist: 24.0,
        				rhs_dist: 24.0,
        				scroll_t: 1.0,
        				width: (min: 768, max: 768),
        				width_image_hint: (min: 544, max: 544),
        			)),
        		),
        		(
        			name: "progress",
        			parent: "body",
        			offset: (x: 0, y: 0),
        			hook: (parent_anchor: BL, self_anchor: TL),
        			render_criteria: [ Progress ],
        			render_anti_criteria: [ Body ],
        			params: ProgressBlock((
        				padding: (left: 18.0, right: 18.0, top: 15.0, bottom: 42.0),
        				border_width: 0.0,
        				border_rounding: 0.0,
        				fill_rounding: 0.0,
        				border_color: (hex: "#1D1F21"),
        				background_color: (hex: "#403D3D"),
        				fill_color: (hex: "#66D9EF"),
        				width: 705.0,
        				height: 24.0,
        			)),
        		),
        		(
        			name: "progress_muted",
        			parent: "body",
        			offset: (x: 0, y: 0),
        			hook: (parent_anchor: BL, self_anchor: TL),
        			render_criteria: [ And([Progress, Body]) ],
        			params: ProgressBlock((
        				padding: (left: 18.0, right: 18.0, top: 15.0, bottom: 42.0),
        				border_width: 0.0,
        				border_rounding: 0.0,
        				fill_rounding: 0.0,
        				border_color: (hex: "#1D1F21"),
        				background_color: (hex: "#403D3D"),
        				fill_color: (hex: "#64888F"),
        				width: 705.0,
        				height: 24.0,
        			)),
        		),
        	],
        )
      '';

      # ── meteo-qt ─────────────────────────────────────────────────────────────────
      "meteo-qt/meteo-qt.conf".text = ''
        [General]
        APPID=30139089f1f08b98e4c16ef46f884148
        CitiesTranslation={}
        City=Midland
        CityList=['Midland_CA_6073363']
        Country=CA
        FontTray="Sans Serif,36,-1,5,50,0,0,0,0,0"
        ID=6073363
        IconsTheme=OpenWeatherMap
        Interval=120
        Proxy=False
        SystemIcons=hicolor
        Toggle_tray_interval=0
        Tray=Temperature
        TrayColor=#000000
        TrayType=temp
        Unit=metric
        Wind_unit=df

        [Logging]
        Level=INFO
      '';

      # ── Inappropriate Video Handler ──────────────────────────────────────────────
      "inappropriate-video-handler/BlackList.txt".source = ../innapropriate-video-handler/BlackList.txt;
      "inappropriate-video-handler/WhiteList.txt".source = ../innapropriate-video-handler/WhiteList.txt;
      "inappropriate-video-handler/wallpaper/blocked.jpg".source =
        ../innapropriate-video-handler/wallpaper/blocked.jpg;
      "inappropriate-video-handler/wallpaper/normal.jpg".source =
        ../innapropriate-video-handler/wallpaper/normal.jpg;
      "inappropriate-video-handler/wallpaper/bathroom.jpg".source =
        ../innapropriate-video-handler/wallpaper/bathroom.jpg;

      # ── Dunst ────────────────────────────────────────────────────────────────────
      "dunst/dunstrc".text = ''
        [global]
        font = DejaVu Sans 18
      '';

    };
  };

  # ── Systemd user services ────────────────────────────────────────────────────
  systemd.user.services = {
    autorandr = {
      Unit = {
        Description = "Autorandr display change";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.autorandr}/bin/autorandr --change";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    dunst = {
      Unit = {
        Description = "Dunst notification daemon";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.dunst}/bin/dunst";
        Restart = "on-failure";
        RestartSec = 1;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    picom = {
      Unit = {
        Description = "Picom X compositor";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.picom}/bin/picom --backend glx";
        Restart = "on-failure";
        RestartSec = 1;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    cbatticon = {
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

    xscreensaver-keyboard-fix = {
      Unit = {
        Description = "Re-apply keyboard layout after xscreensaver deactivates";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.bash}/bin/bash -c 'until ${pkgs.xscreensaver}/bin/xscreensaver-command -version &>/dev/null; do sleep 2; done; ${pkgs.xscreensaver}/bin/xscreensaver-command -watch | while read event; do case \"$event\" in UNBLANK*|AUTH*) ${pkgs.setxkbmap}/bin/setxkbmap -layout us ;; esac; done'";
        Restart = "on-failure";
        RestartSec = 3;
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    inappropriate-video-handler = {
      Unit = {
        Description = "Inappropriate Video Handler daemon";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.inappropriate-video-handler}/bin/inappropriate-video-handler";
        Restart = "on-failure";
        RestartSec = 5;
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    polkit-gnome-authentication-agent-1 = {
      Unit = {
        Description = "polkit-gnome-authentication-agent-1";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
        Restart = "on-failure";
        RestartSec = 1;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    stalonetray = {
      Unit = {
        Description = "stalonetray system tray";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.stalonetray}/bin/stalonetray --geometry 1x1-0+0 --grow-gravity NE --icon-gravity NE --icon-size 36 --slot-size 36 --kludges force_icons_size --window-type dock --window-strut top --skip-taskbar --sticky --background \"#000000\"";
        Restart = "on-failure";
        RestartSec = 1;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    pasystray = {
      Unit = {
        Description = "PulseAudio system tray";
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
        ExecStart = "${pkgs.pasystray}/bin/pasystray";
        Restart = "on-failure";
        RestartSec = 2;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    xscreensaver = {
      Unit = {
        Description = "XScreensaver screen locker";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.xscreensaver}/bin/xscreensaver --no-splash";
        Restart = "on-failure";
        RestartSec = 1;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
