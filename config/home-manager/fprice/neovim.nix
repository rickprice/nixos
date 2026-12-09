{ pkgs, ... }:

{
  # Base Neovim setup is shared with tprice and eric; fprice adds LilyPond.
  imports = [ ../neovim.nix ];

  programs.neovim = {
    initLua = ''

      -- ── nvim-lilypond-suite ───────────────────────────────────────────────────
      require("nvls").setup({
        lilypond = {
          options = {
            pdf_viewer = "zathura",
          },
        },
        player = {
          options = {
            midi_synth       = "fluidsynth",
            audio_format     = "mp3",
            fluidsynth_flags = { "${pkgs.soundfont-fluid}/share/soundfonts/FluidR3_GM2-2.sf2" },
          },
        },
      })
    '';
    plugins = [ pkgs.vimPlugins.nvim-lilypond-suite ];
  };
}
