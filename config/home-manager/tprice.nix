{
  config,
  pkgs,
  lib,
  osConfig,
  ...
}:

{
  home = {
    username = "tprice";
    homeDirectory = "/home/tprice";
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
      pandoc # universal document converter
      texlive.combined.scheme-full # pdflatex, for pandoc's PDF export

      # Dev tools
      git
      gh
      lazygit
      claude-code
      tree-sitter
      prettier

      # Python
      (python3.withPackages (
        ps: with ps; [
          ipython
          requests
          httpx
          black
          mypy
          pylint
          rich
        ]
      ))

      # File manager
      pcmanfm
      gvfs
      lxmenu-data
      tumbler
      ffmpegthumbnailer

      # Document viewers
      atril
      zathura

      # Archive manager
      file-roller

      # Calculator
      gnome-calculator

      # Diff and merge tool
      meld

      # Media
      mpv
      ffmpeg

      # Internet
      _1password-gui
      google-chrome
      discord
      obsidian

      # Graphics
      darktable
      gimp
      inkscape

      # Touchpad management
      touchpad-toggle-daemon

      # Autorandr background selection helpers
      name-time-period
      images-matching-subdirectories
      background-picker

      # XMonad window manager utilities
      arandr
      (feh.override { inherit imlib2Full; })
      dmenu
      xmobar
      gsimplecal
      wezterm
      dunst
      trayer
      networkmanagerapplet
      xscreensaver
      udiskie
      cbatticon
      blueman
      polkit_gnome
      pasystray
      xkb-switch
      system-config-printer
      meteo-qt
      rclone
    ];

    # ── Environment variables ────────────────────────────────────────────────────
    sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
      PAGER = "bat";
      MANPAGER = "sh -c 'col -bx | bat -l man -p'";
      GDK_DPI_SCALE = "1.5";
      QT_SCALE_FACTOR = "1.5";
    };

    activation = {
      # ── Google Chrome ────────────────────────────────────────────────────────────
      setChromePreferences = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        prefFile="$HOME/.config/google-chrome/Default/Preferences"
        downloadDir="/home/tprice/Documents/Dropbox/TamaraDocuments/Downloads"
        # webkit.webprefs.default_font_size values used by chrome://settings/fonts'
        # "Font size" dropdown: Very Small=9, Small=12, Medium=16, Large=20, Very
        # Large=24. 20 mirrors picking "Large" in the UI.
        defaultFontSize=20
        # Chrome holds its own in-memory copy of this file and flushes it back to
        # disk on its own schedule (tab close, settings change, clean exit). An
        # external rewrite while it's running either goes unnoticed until Chrome
        # itself writes next (silently clobbering this edit) or races a Chrome
        # write mid-flight. Skip entirely when Chrome is running; this activation
        # reruns on every switch, so it'll catch up next time Chrome isn't open.
        if ${pkgs.procps}/bin/pgrep -x chrome >/dev/null || ${pkgs.procps}/bin/pgrep -f google-chrome >/dev/null; then
          echo "Chrome is running; skipping Preferences rewrite (will retry on the next switch)."
        elif [ -f "$prefFile" ]; then
          currentFontSize=$(${pkgs.jq}/bin/jq -r '.webkit.webprefs.default_font_size // 0' "$prefFile")
          if [ "$(${pkgs.jq}/bin/jq -r '.download.default_directory // ""' "$prefFile")" != "$downloadDir" ] \
            || [ "$currentFontSize" != "$defaultFontSize" ]; then
            tmp=$(${pkgs.coreutils}/bin/mktemp)
            ${pkgs.jq}/bin/jq --arg dir "$downloadDir" --argjson size "$defaultFontSize" \
              '.download.default_directory = $dir | .webkit.webprefs.default_font_size = $size' "$prefFile" > "$tmp" \
              && ${pkgs.coreutils}/bin/mv "$tmp" "$prefFile"
          fi
        else
          ${pkgs.coreutils}/bin/mkdir -p "$(${pkgs.coreutils}/bin/dirname "$prefFile")"
          ${pkgs.jq}/bin/jq -n --arg dir "$downloadDir" --argjson size "$defaultFontSize" \
            '{"download":{"default_directory":$dir},"webkit":{"webprefs":{"default_font_size":$size}}}' > "$prefFile"
        fi
      '';

      # Nix store files have epoch timestamps, so XMonad's mtime check thinks the
      # source is always older than the binary and skips recompilation. Deleting the
      # binary after each apply forces XMonad to recompile from the updated source on
      # the next login or Mod+Q restart.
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

      # background-picker (M-F5 in xmonad) doesn't create its own cache
      # directory, and silently fails to save a selection without it.
      createBackgroundPickerCacheDir = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        $DRY_RUN_CMD mkdir -p "${config.home.homeDirectory}/.cache/background-picker"
      '';

      # ── XMonad ───────────────────────────────────────────────────────────────────
      forceXmonadRecompile = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        $DRY_RUN_CMD rm -f "${config.home.homeDirectory}/.config/xmonad/xmonad-x86_64-linux"
        /run/current-system/sw/bin/xmonad --restart || true
      '';
    };

    file = {
      ".config/xmonad/xmonad.hs".source = ../xmonad/xmonad-tprice.hs;
      ".xmobarrc".source = ../xmobar/xmobarrc-tprice;

      ".xscreensaver" = {
        force = true;
        text = ''
          timeout:       1:00:00
          cycle:         0:10:00
          lock:          False
          passwdTimeout: 0:00:30
          mode:          random
          selected:      -1
          fade:          False
          unfade:        False
          dpmsEnabled:   True
          dpmsStandby:   1:00:00
          dpmsSuspend:   1:00:00
          dpmsOff:       1:00:00
          programs: \
              maze --root \n\
            GL: superquadrics --root \n\
              attraction --root \n\
          -   blitspin --root \n\
              greynetic --root \n\
              helix --root \n\
              hopalong --root \n\
              imsmap --root \n\
          -   noseguy --root \n\
          -   pyro --root \n\
              qix --root \n\
          -   rocks --root \n\
              rorschach --root \n\
          -   decayscreen --root \n\
              flame --root \n\
              halo --root \n\
              slidescreen --root \n\
              pedal --root \n\
              bouboule --root \n\
              braid --root \n\
              coral --root \n\
              deco --root \n\
              drift --root \n\
          -   fadeplot --root \n\
              galaxy --root \n\
              goop --root \n\
              grav --root \n\
              ifs --root \n\
            GL: jigsaw --root \n\
              julia --root \n\
              kaleidescope --root \n\
            GL: moebius --root \n\
              moire --root \n\
            GL: morph3d --root \n\
              mountain --root \n\
              munch --root \n\
              penrose --root \n\
            GL: pipes --root \n\
              rdbomb --root \n\
            GL: rubik --root \n\
          -   sierpinski --root \n\
          -   slip --root \n\
            GL: sproingies --root \n\
              starfish --root \n\
              strange --root \n\
              swirl --root \n\
              triangle --root \n\
              xjack --root \n\
              xlyap --root \n\
            GL: atlantis --root \n\
          -   bsod --root \n\
            GL: bubble3d --root \n\
            GL: cage --root \n\
          -   crystal --root \n\
              cynosure --root \n\
              discrete --root \n\
          -   distort --root \n\
              epicycle --root \n\
              flow --root \n\
            GL: glplanet --root \n\
              interference --root \n\
              kumppa --root \n\
          - GL: lament --root \n\
              moire2 --root \n\
          - GL: sonar --root \n\
            GL: stairs --root \n\
              truchet --root \n\
          -   vidwhacker --root \n\
          -   webcollage --root \n\
              blaster --root \n\
              bumps --root \n\
              ccurve --root \n\
              compass --root \n\
          -   deluxe --root \n\
          -   demon --root \n\
            GL: extrusion --root \n\
          -   loop --root \n\
          -   penetrate --root \n\
              petri --root \n\
              phosphor --root \n\
            GL: pulsar --root \n\
          -   ripples --root \n\
              shadebobs --root \n\
            GL: sierpinski3d --root \n\
          -   spotlight --root \n\
              squiral --root \n\
              wander --root \n\
          -   xflame --root \n\
              xmatrix --root \n\
            GL: gflux --root \n\
          -   nerverot --root \n\
              xrayswarm --root \n\
              xspirograph --root \n\
          - GL: circuit --root \n\
          - GL: dangerball --root \n\
          - GL: dnalogo --root \n\
            GL: engine --root \n\
            GL: flipscreen3d --root \n\
            GL: gltext --root \n\
            GL: menger --root \n\
          - GL: molecule --root \n\
          -   rotzoomer --root \n\
              scooter --root \n\
              speedmine --root \n\
            GL: starwars --root \n\
            GL: stonerview --root \n\
              vermiculate --root \n\
              whirlwindwarp --root \n\
          -   zoom --root \n\
              anemone --root \n\
              apollonian --root \n\
            GL: boxed --root \n\
            GL: cubenetic --root \n\
            GL: endgame --root \n\
              euler2d --root \n\
              fluidballs --root \n\
            GL: flurry --root \n\
          - GL: glblur --root \n\
            GL: glsnake --root \n\
              halftone --root \n\
            GL: juggler3d --root \n\
            GL: lavalite --root \n\
          -   polyominoes --root \n\
            GL: queens --root \n\
          - GL: sballs --root \n\
            GL: spheremonics --root \n\
              twang --root \n\
            GL: antspotlight --root \n\
          -   apple2 --root \n\
            GL: atunnel --root \n\
          -   barcode --root \n\
            GL: blinkbox --root \n\
            GL: blocktube --root \n\
          - GL: bouncingcow --root \n\
              cloudlife --root \n\
            GL: cubestorm --root \n\
              eruption --root \n\
            GL: flipflop --root \n\
            GL: flyingtoasters --root \n\
              fontglide --root \n\
          - GL: gleidescope --root \n\
            GL: glknots --root \n\
            GL: glmatrix --root \n\
          - GL: glslideshow --root \n\
            GL: hypertorus --root \n\
          - GL: jigglypuff --root \n\
              metaballs --root \n\
          - GL: mirrorblob --root \n\
              piecewise --root \n\
            GL: polytopes --root \n\
              pong --root \n\
              popsquares --root \n\
            GL: surfaces --root \n\
          -   xanalogtv --root \n\
              abstractile --root \n\
              anemotaxis --root \n\
            GL: antinspect --root \n\
              fireworkx --root \n\
              fuzzyflakes --root \n\
              intermomentary --root \n\
              interaggregate --root \n\
          -   memscroller --root \n\
            GL: noof --root \n\
              pacman --root \n\
            GL: pinion --root \n\
            GL: polyhedra --root \n\
          - GL: providence --root \n\
              substrate --root \n\
              wormhole --root \n\
            GL: antmaze --root \n\
            GL: boing --root \n\
              boxfit --root \n\
          - GL: carousel --root \n\
              celtic --root \n\
            GL: crackberg --root \n\
            GL: cube21 --root \n\
              fiberlamp --root \n\
          - GL: fliptext --root \n\
            GL: glhanoi --root \n\
            GL: tangram --root \n\
            GL: timetunnel --root \n\
            GL: glschool --root \n\
            GL: topblock --root \n\
            GL: cubicgrid --root \n\
              cwaves --root \n\
            GL: gears --root \n\
          - GL: glcells --root \n\
            GL: lockward --root \n\
              m6502 --root \n\
            GL: moebiusgears --root \n\
            GL: voronoi --root \n\
            GL: hypnowheel --root \n\
            GL: klein --root \n\
          -   lcdscrub --root \n\
          - GL: photopile --root \n\
            GL: skytentacles --root \n\
            GL: rubikblocks --root \n\
            GL: companioncube --root \n\
            GL: hilbert --root \n\
            GL: tronbit --root \n\
            GL: geodesic --root \n\
              hexadrop --root \n\
            GL: kaleidocycle --root \n\
            GL: quasicrystal --root \n\
            GL: unknownpleasures --root \n\
              binaryring --root \n\
            GL: cityflow --root \n\
            GL: geodesicgears --root \n\
            GL: projectiveplane --root \n\
            GL: romanboy --root \n\
          -   tessellimage --root \n\
            GL: winduprobot --root \n\
            GL: splitflap --root \n\
            GL: cubestack --root \n\
            GL: cubetwist --root \n\
            GL: discoball --root \n\
            GL: dymaxionmap --root \n\
            GL: energystream --root \n\
            GL: hexstrut --root \n\
            GL: hydrostat --root \n\
            GL: raverhoop --root \n\
            GL: splodesic --root \n\
            GL: unicrud --root \n\
          - GL: esper --root \n\
          - GL: vigilance --root \n\
            GL: crumbler --root \n\
              filmleader --root \n\
          -   glitchpeg --root \n\
          - GL: handsy --root \n\
            GL: maze3d --root \n\
          - GL: peepers --root \n\
            GL: razzledazzle --root \n\
          -   vfeedback --root \n\
            GL: deepstars --root \n\
            GL: gravitywell --root \n\
            GL: beats --root \n\
            GL: covid19 --root \n\
            GL: etruscanvenus --root \n\
            GL: gibson --root \n\
          - GL: headroom --root \n\
            GL: sphereeversion --root \n\
              binaryhorizon --root \n\
              marbling --root \n\
          - GL: chompytower --root \n\
            GL: hextrail --root \n\
            GL: mapscroller --root \n\
            GL: nakagin --root \n\
          - GL: squirtorus --root \n\
            GL: cubocteversion --root \n\
          -   droste --root \n\
            GL: papercube --root \n\
          - GL: skulloop --root \n\
            GL: highvoltage --root \n\
            GL: kallisti --root \n\
          - GL: klondike --root \n\
          - GL: dumpsterfire --root \n\
            GL: hopffibration --root \n\
            GL: platonicfolding --root \n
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

        rebuild = "sudo nixos-rebuild switch --flake /etc/nixos#${osConfig.networking.hostName}";
      };

      history = {
        size = 10000;
        save = 10000;
        ignoreDups = true;
        share = true;
      };

      initContent = ''
        [ -f ~/.ssh/id_ed25519 ] && eval "$(keychain --quiet --eval ~/.ssh/id_ed25519)"

        bindkey -v

        bindkey '^R' history-incremental-search-backward

        source ${pkgs.fzf}/share/fzf/key-bindings.zsh
        source ${pkgs.fzf}/share/fzf/completion.zsh

        # Default PDF output to xelatex + a monospace font with box-drawing glyphs: plain
        # pdflatex can't render Unicode characters like the ├│└─ in markdown folder-tree
        # diagrams, and xelatex's own default monospace font (Latin Modern Mono) is
        # missing those glyphs too. Checked against $*, not the rebuilt args, and only
        # when absent, since pandoc concatenates (not overrides) a repeated -V key --
        # "-V monofont=Foo -V monofont=Bar" renders as the font "FooBar", so this must
        # never add its own -V monofont alongside one the caller already passed.
        pandoc() {
          local args=("$@")
          [[ "$*" != *--pdf-engine* ]] && args=(--pdf-engine=xelatex "$args[@]")
          [[ "$*" != *monofont* ]] && args=(-V monofont="DejaVu Sans Mono" "$args[@]")
          command pandoc "$args[@]"
        }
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
          name = "Tamara Price";
          email = "tprice@pricemail.ca";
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

    # ── Editor ──────────────────────────────────────────────────────────────────
    neovim = {
      enable = true;
      defaultEditor = true;
      vimAlias = true;
      viAlias = true;
      initLua = builtins.readFile ../nvim/init.lua;
      plugins = with pkgs.vimPlugins; [
        # Completion
        blink-cmp
        friendly-snippets

        # Colorscheme
        nightfox-nvim

        # File types
        csv-vim

        # Formatting
        conform-nvim

        # Git
        gitsigns-nvim
        neogit
        diffview-nvim

        # Navigation
        hop-nvim
        telescope-nvim

        # Marks
        marks-nvim

        # LSP
        mason-nvim
        nvim-lspconfig
        typescript-tools-nvim

        # Treesitter with grammars
        (nvim-treesitter.withPlugins (
          p: with p; [
            bash
            typescript
            tsx
            javascript
            json
            html
            css
            scss
            lua
            markdown
            markdown_inline
            python
            regex
            vim
            yaml
          ]
        ))

        # UI / diagnostics
        noice-nvim
        nui-nvim
        nvim-notify
        nvim-web-devicons
        rainbow-delimiters-nvim
        symbols-outline-nvim
        todo-comments-nvim
        trouble-nvim
        which-key-nvim
        zen-mode-nvim

        # Editing
        nvim-autopairs
        toggleterm-nvim
        vim-fetch

        # Debugging
        nvim-dap
        nvim-dap-ui
        nvim-nio

        # Notes
        obsidian-nvim

        # Shared dependencies
        plenary-nvim
      ];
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
      '';
    };

    # ── Autorandr ────────────────────────────────────────────────────────────────
    autorandr = {
      enable = true;

      hooks.postswitch = {
        "05_set_keyboard" = ''
          #! /usr/bin/bash
          setxkbmap -layout us,us -variant ,dvorak
        '';

        "05_restart_trayer" = ''
          #! /usr/bin/bash
          systemctl --user restart trayer.service
        '';

        "07_numlock" = ''
          #! /usr/bin/bash
          numlockx on
        '';

        # Decoupled from autorandr.service itself: setting the wallpaper needs
        # the Dropbox mount, but trayer/numlock/keyboard above don't, and
        # shouldn't fail just because Dropbox is unreachable. This hook only
        # kicks off autorandr-wallpaper.service and doesn't wait on it or
        # propagate its failure.
        "10_setup_feh" = ''
          #! /usr/bin/bash
          systemctl --user --no-block start autorandr-wallpaper.service
        '';

        # Half of the AND-gate for display-ready.target (see its definition
        # below): marks "autorandr has actually applied a profile this session"
        # and, only once XMonad's startup half has also happened, starts the
        # target. See xmonad-ready.service's comment for why it's an AND rather
        # than either trigger alone. --no-block on the target start because this
        # hook runs synchronously inside autorandr's own still-running process
        # (autorandr.service hasn't exited yet) -- a blocking call here would
        # wait on a job that can't finish until this hook returns.
        "15_start_display_ready" = ''
          #! /usr/bin/bash
          systemctl --user start autorandr-settled.service
          systemctl --user is-active --quiet xmonad-ready.service && systemctl --user --no-block start display-ready.target
          true
        '';
      };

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
    "Xft.dpi" = "144";
  };

  # Default GTK font, matched to xmobar's "Sans-20" rather than left at
  # GTK's own default (Sans 10 at this DPI/scale is too small to read).
  gtk = {
    enable = true;
    font.name = "Sans 20";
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
        "application/zip" = "org.gnome.FileRoller.desktop";
        "application/x-zip" = "org.gnome.FileRoller.desktop";
        "application/x-zip-compressed" = "org.gnome.FileRoller.desktop";
        "application/x-tar" = "org.gnome.FileRoller.desktop";
        "application/x-bzip2" = "org.gnome.FileRoller.desktop";
        "application/x-gzip" = "org.gnome.FileRoller.desktop";
        "application/x-xz" = "org.gnome.FileRoller.desktop";
        "application/x-7z-compressed" = "org.gnome.FileRoller.desktop";
        "application/x-rar" = "org.gnome.FileRoller.desktop";
        "application/x-rar-compressed" = "org.gnome.FileRoller.desktop";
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

      "gtk-3.0/gtk.css".text = ''
        calendar {
          font-size: 150%;
        }
      '';

      # xmobar bar is exactly 36px tall (TopSize L 90 36); yoffset pushes gsimplecal
      # below the bar instead of overlapping it when clicking the clock.
      "gsimplecal/config".text = ''
        mainwindow_yoffset = 40
      '';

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
        # --force: tprice has no external monitor, so the detected profile
        # never changes across boots and a plain --change becomes a no-op,
        # silently skipping the postswitch hooks (07_numlock, etc.) every
        # login. --force re-applies and re-runs them unconditionally.
        ExecStart = "${pkgs.autorandr}/bin/autorandr --change --force";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # Split out from autorandr.service: setting the wallpaper needs the
    # Dropbox mount to be up, but the rest of autorandr's postswitch hooks
    # (trayer, numlock, keyboard layout) don't and shouldn't fail just because
    # Dropbox is unreachable. Runs once at login (WantedBy) and is re-triggered
    # on every display change by the 10_setup_feh postswitch hook above.
    autorandr-wallpaper = {
      Unit = {
        Description = "Set desktop wallpaper from Dropbox backgrounds";
        After = [
          "graphical-session.target"
          "rclone-dropbox.service"
        ];
        Requires = [ "rclone-dropbox.service" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "oneshot";
        ExecStart =
          let
            script = pkgs.writeShellScript "autorandr-wallpaper" ''
              SELECTED_BACKGROUND_FILE="$HOME/.cache/background-picker/selected-background.txt"
              if [ -s "$SELECTED_BACKGROUND_FILE" ]; then
                ${pkgs.feh}/bin/feh --no-fehbg --bg-max "$(cat "$SELECTED_BACKGROUND_FILE")"
              else
                DROPBOX_LOCATION=$(find ~/Documents -type d -name Dropbox -print -quit)
                BACKGROUNDS_DIR="$DROPBOX_LOCATION/Pictures/SharedBackgrounds/''${USER}Backgrounds"
                PERSON_SPECIFIC="''${USER}Specific"
                THEME_DIRS="$PERSON_SPECIFIC Default $(${pkgs.name-time-period}/bin/name_time_period)"
                ${pkgs.feh}/bin/feh --no-fehbg --bg-max $(${pkgs.images-matching-subdirectories}/bin/images_matching_subdirectories --names-only --limit 4 $BACKGROUNDS_DIR $THEME_DIRS)
              fi
            '';
          in
          "${script}";
        RemainAfterExit = false;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # One half of the AND-gate for display-ready.target: marks "XMonad has
    # reached its startup hook this session" and, only once the other half
    # (autorandr-settled.service, set by the 15_start_display_ready postswitch
    # hook above) has also happened, starts the target. See the comment there
    # for why this needs to be an AND rather than either trigger alone.
    xmonad-ready = {
      Unit = {
        Description = "Marker: XMonad has reached its startup hook this session";
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${pkgs.coreutils}/bin/true";
      };
    };

    autorandr-settled = {
      Unit = {
        Description = "Marker: autorandr has applied a profile this session";
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${pkgs.coreutils}/bin/true";
      };
    };

    touchpad-toggle-daemon = {
      Unit = {
        Description = "Disable the touchpad while an external mouse is connected";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.touchpad-toggle-daemon}/bin/touchpad-toggle-daemon";
        Restart = "on-failure";
        RestartSec = 1;
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    onepassword = {
      Unit = {
        Description = "1Password password manager";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs._1password-gui}/bin/1password --silent";
        Restart = "on-failure";
        RestartSec = 5;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    discord = {
      Unit = {
        Description = "Discord messaging client";
        # Not WantedBy anything -- only started via display-ready.target (see
        # its definition below), since xmonad's manageHook shifts Discord to
        # the "IM" workspace, whose screen mapping isn't settled until then.
        After = [
          "graphical-session.target"
          "display-ready.target"
          "trayer.service"
        ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        # --start-minimized races trayer.service -- "After" only guarantees
        # trayer's unit is active, not that it's finished registering with the
        # tray protocol yet, so Discord can exit before a tray exists to
        # minimize into. fprice's working fwork config doesn't use this flag.
        ExecStart = "${pkgs.discord}/bin/discord";
        Restart = "on-failure";
        RestartSec = 5;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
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

    flameshot = {
      Unit = {
        Description = "Flameshot screenshot tool";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.flameshot}/bin/flameshot";
        Restart = "on-failure";
        RestartSec = 1;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    system-config-printer-applet = {
      Unit = {
        Description = "system-config-printer tray applet";
        After = [
          "graphical-session.target"
          "trayer.service"
          "dunst.service"
        ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.system-config-printer}/bin/system-config-printer-applet";
        Restart = "on-failure";
        RestartSec = 5;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    blueman-applet = {
      Unit = {
        Description = "Blueman Bluetooth manager applet";
        After = [
          "graphical-session.target"
          "trayer.service"
        ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.blueman}/bin/blueman-applet";
        Restart = "on-failure";
        RestartSec = 5;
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
          "trayer.service"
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

    # Rclone Dropbox FUSE mount
    rclone-dropbox = {
      Unit = {
        Description = "Rclone Dropbox FUSE mount";
        After = [ "network-online.target" ];
        Wants = [ "network-online.target" ];
      };
      Service = {
        Type = "notify";
        ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p /home/tprice/Documents/Dropbox";
        ExecStart = "${pkgs.rclone}/bin/rclone mount Dropbox: /home/tprice/Documents/Dropbox --vfs-cache-mode full --vfs-cache-max-size 500G --buffer-size 256M --vfs-read-ahead 512M --vfs-read-chunk-size 32M --vfs-read-chunk-size-limit 1G --dir-cache-time 1h --poll-interval 30s --transfers 8";
        ExecStop = "${pkgs.fuse3}/bin/fusermount3 -u /home/tprice/Documents/Dropbox";
        Restart = "on-failure";
        RestartSec = 5;
        TimeoutStopSec = 15;
      };
      Install.WantedBy = [ "default.target" ];
    };

    kwalletd6 = {
      Unit = {
        Description = "KWallet password manager daemon";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "dbus";
        BusName = "org.kde.kwalletd6";
        ExecStart = "${pkgs.kdePackages.kwallet}/bin/kwalletd6";
        Restart = "on-failure";
        RestartSec = 1;
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    kwallet-pam-unlock = {
      Unit = {
        Description = "Unlock KWallet from PAM credentials";
        After = [ "kwalletd6.service" ];
        Requires = [ "kwalletd6.service" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.kdePackages.kwallet-pam}/libexec/pam_kwallet_init";
        RemainAfterExit = false;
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
        # Wait for xscreensaver to start, then watch for UNBLANK/AUTH events and
        # re-apply the layout because xscreensaver resets the active XKB group when
        # it releases the keyboard grab.
        ExecStart = "${pkgs.bash}/bin/bash -c 'until ${pkgs.xscreensaver}/bin/xscreensaver-command -version &>/dev/null; do sleep 2; done; ${pkgs.xscreensaver}/bin/xscreensaver-command -watch | while read event; do case \"$event\" in UNBLANK*|AUTH*) ${pkgs.setxkbmap}/bin/setxkbmap -layout us,us -variant ,dvorak ;; esac; done'";
        Restart = "on-failure";
        RestartSec = 3;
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

    trayer = {
      Unit = {
        Description = "Trayer system tray";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.trayer}/bin/trayer --edge top --align right --widthtype request --SetDockType true --SetPartialStrut true --expand true --tint 0x000000 --height 36";
        Restart = "on-failure";
        RestartSec = 1;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    nm-applet = {
      Unit = {
        Description = "NetworkManager tray applet";
        After = [
          "graphical-session.target"
          "trayer.service"
          "dunst.service"
        ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.networkmanagerapplet}/bin/nm-applet";
        Restart = "on-failure";
        RestartSec = 2;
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
          "trayer.service"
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

    udiskie = {
      Unit = {
        Description = "Udiskie automount tray";
        After = [
          "graphical-session.target"
          "trayer.service"
          "dunst.service"
        ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.udiskie}/bin/udiskie --tray";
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

  # Single gate for every GUI app whose window placement/geometry depends on
  # the monitor layout (currently just Discord -- see its Unit comment).
  # Deliberately not WantedBy anything: if it started at the same time as
  # autorandr.service via graphical-session.target like everything else, it'd
  # race it exactly like before. Instead this only ever starts once both
  # xmonad-ready.service and autorandr-settled.service above are active (see
  # their comment for why it's an AND of the two, not either alone). Once
  # started, it's left alone: per observation this race only happens at
  # login, so there's no postswitch hook to restart it -- a later monitor
  # change shouldn't bounce these apps. Any new app whose startup cares about
  # the monitor layout should join this target's Wants= rather than growing
  # its own graphical-session.target After=.
  systemd.user.targets.display-ready = {
    Unit = {
      Description = "Display geometry settled -- safe to start apps that depend on it";
      After = [
        "xmonad-ready.service"
        "autorandr-settled.service"
      ];
      Wants = [
        "discord.service"
      ];
    };
  };
}
