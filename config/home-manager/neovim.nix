# Shared Neovim setup (fwork/daw baseline), used by fprice, tprice and eric.
# fprice/neovim.nix imports this and layers the LilyPond suite on top.
{ pkgs, ... }:

{
  home.packages = [
    pkgs.neovide
    # Gives Neovide the same font WezTerm uses by default (its built-in
    # JetBrains Mono + Symbols Nerd Font Mono fallback) in a single font,
    # since Neovide can't fall back across fonts the way WezTerm does.
    pkgs.nerd-fonts.jetbrains-mono
    # snacks.nvim's image module shells out to `gs` to render PDFs inline,
    # to `magick`/`convert` to display non-PNG images, and to `mmdc` to
    # render Mermaid diagrams (provided here by mermaid-rs-renderer; see
    # config/packages/mermaid-rs-renderer.nix and the `image.convert.mermaid`
    # override in config/nvim/init.lua).
    pkgs.ghostscript
    pkgs.imagemagick
    pkgs.mermaid-rs-renderer
  ];

  programs.neovim = {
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

      # Markdown
      markview-nvim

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
          rust
          haskell
        ]
      ))

      # UI / diagnostics
      noice-nvim
      nui-nvim # required by noice
      nvim-notify # required by noice
      nvim-web-devicons # icons for telescope, trouble, etc.
      rainbow-delimiters-nvim
      outline-nvim # maintained fork of symbols-outline-nvim (which calls APIs removed in nvim 0.12)
      todo-comments-nvim
      trouble-nvim
      which-key-nvim
      snacks-nvim # terminal + zen (replaces toggleterm-nvim/zen-mode-nvim)

      # Editing
      nvim-autopairs
      vim-fetch

      # AI
      claudecode-nvim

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
}
