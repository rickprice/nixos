{ pkgs, ... }:

let
  # services.pipewire.jack.enable is deprecated (it put PipeWire's libjack on
  # a global LD_LIBRARY_PATH), so each JACK-capable app is wrapped instead:
  # every executable in bin/ gets PipeWire's JACK library first on its
  # LD_LIBRARY_PATH, so it talks to PipeWire rather than looking for a real
  # jackd. Anything not wrapped here can still be run as `pw-jack <app>`.
  withPipewireJack =
    pkg:
    pkgs.symlinkJoin {
      name = "${pkg.pname or pkg.name}-pw-jack";
      paths = [ pkg ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        for f in "$out"/bin/*; do
          [ -x "$f" ] && [ ! -d "$f" ] || continue
          wrapProgram "$f" --prefix LD_LIBRARY_PATH : "${pkgs.pipewire.jack}/lib"
        done
      '';
    };
in
{
  home.packages = with pkgs; [
    # CLI essentials
    wl-clipboard # Wayland clipboard (wl-copy / wl-paste) for Neovim
    xclip # X11 clipboard for Neovim
    wmctrl # X11 window manager control
    xdotool # X11 window/input automation
    ripgrep # fast grep
    fd # fast find
    bat # cat with syntax highlighting
    eza # modern ls
    fzf # fuzzy finder
    jq # JSON processor
    htop # process viewer
    curl
    wget
    unzip
    tree
    usbutils # lsusb
    pandoc # universal document converter
    texliveFull # pdflatex, for pandoc's PDF export

    # Dev tools
    git
    gh # GitHub CLI
    lazygit
    claude-code
    tree-sitter # tree-sitter CLI (nvim-treesitter health check)
    prettier # JS/TS/CSS/HTML/Markdown formatter (conform.nvim)
    gcc
    gnumake
    cmake
    pkg-config
    gdb
    clang-tools # clangd, clang-format, clang-tidy
    dbeaver-bin # database GUI
    beekeeper-studio # database GUI

    # Nixpkgs contribution tools
    nixfmt # official Nix formatter nixpkgs CI enforces
    nixpkgs-reviewFull # builds a PR/working-tree diff + reverse deps to confirm nothing broke
    nix-update # semi-automated version/hash bumps for package updates
    nix-tree # inspect dependency closures of built derivations
    statix # Nix anti-pattern linter
    deadnix # finds dead/unused Nix code

    # X11 development libraries (dev outputs include headers and .pc files)
    libx11.dev
    libxext.dev
    libxrender.dev
    libxrandr.dev
    libxcursor.dev
    libxi.dev
    libxinerama.dev
    libxfixes.dev
    libxcomposite.dev
    libxdamage.dev
    libxtst # no dev output
    libxft.dev
    libxcb.dev

    # Rust
    cargo
    rustc
    rust-analyzer

    # Python
    (python3.withPackages (
      ps: with ps; [
        ipython # enhanced REPL
        requests # HTTP client
        httpx # async HTTP client
        rich # terminal formatting
      ]
    ))

    # Audio production
    # Ardour, Carla and the rest link against PipeWire's JACK library instead
    # of the real JACK (see withPipewireJack above). Without this, Carla's
    # JACK backend can't connect to PipeWire and the plugin scanner never
    # initialises.
    (withPipewireJack ardour)
    calf
    guitarix-wrapped
    (withPipewireJack carla)
    pkgs.pipewire.jack # provides pw-jack for running any JACK app under PipeWire
    qpwgraph
    midisnoop
    (withPipewireJack touchosc)
    (withPipewireJack protokol) # Hexler's MIDI/OSC/gamepad input monitor
    liblo # oscsend / oscdump / oscsendfile CLI tools for OSC debugging

    (withPipewireJack lsp-plugins)
    (withPipewireJack sfizz-ui)
    (withPipewireJack x42-plugins)
    # x42-gmsynth
    # x42-avldrums
    (withPipewireJack dragonfly-reverb)
    caps # Tim Goetze PlateX2 and others

    # Music notation
    musescore
    lilypond
    frescobaldi
    (withPipewireJack denemo)
    (withPipewireJack rosegarden)

    # nvim-lilypond-suite dependencies
    zathura # PDF viewer with auto-reload for the compile-view cycle
    (withPipewireJack fluidsynth) # MIDI synthesizer (nvls player)
    soundfont-fluid # GM soundfont for fluidsynth
    ffmpeg # converts fluidsynth raw PCM output to mp3

    # My MIDI controller/OSC controller
    midi-daemon
    midi-staff-trainer
    name-time-period
    images-matching-subdirectories
    background-picker
    md-to-svg
    markdown-timesheet
    csvargs
    darktable-import-xmp
    label-qr-gui
    photo-splitter
    (withPipewireJack ltc-tools)
    (pkgs.writeShellScriptBin "BackupComputer" (builtins.readFile ../../scripts/BackupComputer.sh))
    (pkgs.writeShellScriptBin "ProcessRawImages" (builtins.readFile ../../scripts/ProcessRawImages.sh))

    # ProcessRawImages dependencies
    exiftool
    trash-cli

    volumepanningstereo-lv2

    # File manager
    pcmanfm
    gvfs # trash, network shares, MTP device support for pcmanfm
    lxmenu-data # applications menu in pcmanfm sidebar
    tumbler # D-Bus thumbnail service (images, fonts, PDF)
    ffmpegthumbnailer # video thumbnails via tumbler

    # Document viewer
    atril

    # Archive manager
    file-roller

    # Calculator
    gnome-calculator

    # Diff and merge tool
    meld

    # Media playback
    mpv

    # Office
    libreoffice
    hunspell
    hunspellDicts.en_CA
    _1password-gui

    # Internet
    google-chrome
    discord
    obsidian

    # Graphics
    darktable
    gimp
    inkscape
    rapidraw # RAW photo editor

    # Video editing
    kdePackages.kdenlive
    mediainfo # media info panel
    frei0r # video effects plugins
    glaxnimate # vector animation editor (title/animation tool)
    v4l-utils # webcam / capture card support
    opencv # motion tracking

    # Screen recording / streaming
    obs-studio

    # XMonad window manager utilities
    arandr
    (feh.override { inherit imlib2Full; })
    dmenu
    xmobar
    gsimplecal
    wezterm
    dunst
    stalonetray
    xkb-switch
    (pkgs.writeShellScriptBin "CopyQuarter" (builtins.readFile ../../scripts/CopyQuarter.sh))
    networkmanagerapplet
    xscreensaver
    udiskie
    blueman
    polkit_gnome
    pasystray
    system-config-printer
    meteo-qt
    rclone
  ];
}
