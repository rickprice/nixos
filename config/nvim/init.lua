-- ── Options ───────────────────────────────────────────────────────────────
vim.g.mapleader         = " "
vim.g.maplocalleader    = " "
vim.g.loaded            = 1
vim.g.loaded_netrwPlugin = 1
vim.g.autoformat        = false
vim.g.vimwiki_global_ext = 0
vim.g.history           = 10000
vim.g.markdown_fenced_languages = { "html", "javascript", "typescript", "css", "scss", "lua", "vim" }

local opt = vim.opt
opt.backspace      = { "indent", "eol", "start" }
opt.clipboard      = "unnamed"
opt.colorcolumn    = "100"
opt.completeopt    = "menu,menuone,noselect"
opt.cursorcolumn   = false
opt.cursorline     = false
opt.encoding       = "utf-8"
opt.expandtab      = true
opt.foldlevel      = 99
opt.foldenable     = false
opt.foldmethod     = "expr"
opt.foldexpr       = "v:lua.vim.treesitter.foldexpr()"
opt.formatoptions  = "l"
opt.guicursor      = "n-v-c-sm:block,i-ci-ve:ver25-Cursor,r-cr-o:hor20"
opt.hidden         = true
opt.hlsearch       = true
opt.ignorecase     = true
opt.inccommand     = "split"
opt.incsearch      = true
opt.joinspaces     = false
opt.linebreak      = true
opt.list           = true
opt.listchars      = "eol:¬,tab:>·,trail:~,extends:>,precedes:<,space:␣"
opt.mouse          = "a"
opt.number         = false
opt.relativenumber = false
opt.scrolloff      = 4
opt.shiftround     = true
opt.shiftwidth     = 4
opt.showmode       = false
opt.sidescrolloff  = 8
opt.signcolumn     = "auto:9"
opt.smartcase      = true
opt.smartindent    = true
opt.spelllang      = { "en_gb" }
opt.splitbelow     = true
opt.splitright     = true
opt.tabstop        = 4
opt.termguicolors  = true
opt.undodir        = vim.fn.stdpath("config") .. "/undo"
opt.undofile       = true
opt.undolevels     = 10000
opt.wrap           = true
opt.wrapscan       = false
vim.o.whichwrap    = vim.o.whichwrap .. "<,>"

-- ── Neovide ───────────────────────────────────────────────────────────────
-- Match WezTerm, which renders with its built-in JetBrains Mono + Symbols
-- Nerd Font Mono fallback (see `wezterm ls-fonts`). Neovide has no terminal
-- font fallback chain to inherit, so it needs one font with both ligatures
-- and Nerd Font glyphs built in, installed via home-manager's neovim.nix.
if vim.g.neovide then
  vim.o.guifont = "JetBrainsMono Nerd Font Mono:h11"
  vim.g.neovide_cursor_animation_length = 0
end

-- ── Autocmds ──────────────────────────────────────────────────────────────
vim.api.nvim_create_autocmd("TextYankPost", {
  callback = function() vim.hl.on_yank({ on_visual = true }) end,
})

-- ── Filetype detection (Next.js) ──────────────────────────────────────────
vim.filetype.add({
  extension = { mdx = "mdx" },
  filename  = {
    [".eslintrc.json"] = "json",
    ["next.config.js"] = "javascript",
    ["next.config.ts"] = "typescript",
  },
})

-- ── Auto-setup helper ─────────────────────────────────────────────────────
-- For each { "module.name", opts = {} } entry, calls require(mod).setup(opts).
-- Skips gracefully if the plugin is missing or has no setup().
local function setup_all(specs)
  for _, spec in ipairs(specs) do
    local mod  = spec[1]
    local opts = spec.opts or {}
    local ok, plugin = pcall(require, mod)
    if ok and type(plugin) == "table" and type(plugin.setup) == "function" then
      local ok2, err = pcall(plugin.setup, opts)
      if not ok2 then
        vim.notify("[nvim] " .. mod .. ": " .. tostring(err), vim.log.levels.WARN)
      end
    elseif not ok then
      vim.notify("[nvim] could not load: " .. mod, vim.log.levels.WARN)
    end
  end
end

-- ── Plugins ───────────────────────────────────────────────────────────────
-- Plugins that only need setup({}) with no custom options.
setup_all({
  { "marks" },
  { "nvim-autopairs" },
  { "outline" },
  { "mason" },
  { "neogit" },
  { "telescope" },
  { "todo-comments" },
  { "markview" },
})

-- ── Colorscheme ───────────────────────────────────────────────────────────
require("nightfox").setup({ options = { transparent = true } })
vim.cmd.colorscheme("nightfox")

-- ── Treesitter ────────────────────────────────────────────────────────────
-- nvim-treesitter 0.10+ removed the configs module; highlight/indent are
-- now built-in neovim features. Parsers are provided by Nix.
vim.api.nvim_create_autocmd("FileType", {
  callback = function() pcall(vim.treesitter.start) end,
})

-- ── Completion ────────────────────────────────────────────────────────────
require("blink.cmp").setup({
  keymap     = { preset = "default" },
  appearance = { nerd_font_variant = "mono" },
  completion = { documentation = { auto_show = false } },
  sources    = {
    default = { "lsp", "path", "snippets", "buffer" },
    providers = {
      lsp      = { name = "LSP",     fallbacks = { "buffer" } },
      path     = { name = "Path",    score_offset = -3 },
      snippets = { name = "Snippet", score_offset = -1 },
      buffer   = { name = "Text",    fallbacks = {} },
    },
  },
  fuzzy = { implementation = "prefer_rust_with_warning" },
})

-- ── Formatting ────────────────────────────────────────────────────────────
require("conform").setup({
  formatters_by_ft = {
    javascript      = { "prettier" },
    javascriptreact = { "prettier" },
    typescript      = { "prettier" },
    typescriptreact = { "prettier" },
    json            = { "prettier" },
    html            = { "prettier" },
    css             = { "prettier" },
    scss            = { "prettier" },
    markdown        = { "prettier" },
    yaml            = { "prettier" },
  },
  format_on_save = { timeout_ms = 500, lsp_fallback = true },
})

-- ── Git ───────────────────────────────────────────────────────────────────
require("gitsigns").setup({
  signs = {
    add          = { text = "▎" },
    change       = { text = "▎" },
    delete       = { text = "" },
    topdelete    = { text = "" },
    changedelete = { text = "▎" },
    untracked    = { text = "▎" },
  },
  on_attach = function(buf)
    local gs = package.loaded.gitsigns
    local function map(mode, l, r, desc)
      vim.keymap.set(mode, l, r, { buffer = buf, desc = desc })
    end
    map("n",       "]h",          gs.next_hunk,                                   "Next Hunk")
    map("n",       "[h",          gs.prev_hunk,                                   "Prev Hunk")
    map({"n","v"}, "<leader>ghs", ":Gitsigns stage_hunk<CR>",                     "Stage Hunk")
    map({"n","v"}, "<leader>ghr", ":Gitsigns reset_hunk<CR>",                     "Reset Hunk")
    map("n",       "<leader>ghS", gs.stage_buffer,                                "Stage Buffer")
    map("n",       "<leader>ghu", gs.undo_stage_hunk,                             "Undo Stage Hunk")
    map("n",       "<leader>ghR", gs.reset_buffer,                                "Reset Buffer")
    map("n",       "<leader>ghp", gs.preview_hunk,                                "Preview Hunk")
    map("n",       "<leader>ghb", function() gs.blame_line({ full = true }) end,  "Blame Line")
    map("n",       "<leader>ghd", gs.diffthis,                                    "Diff This")
    map("n",       "<leader>ghD", function() gs.diffthis("~") end,                "Diff This ~")
    map({"o","x"}, "ih",          ":<C-U>Gitsigns select_hunk<CR>",               "Select Hunk")
  end,
})

-- ── Hop ───────────────────────────────────────────────────────────────────
vim.cmd("hi HopNextKey  guifg=#ff9900")
vim.cmd("hi HopNextKey1 guifg=#ff9900")
vim.cmd("hi HopNextKey2 guifg=#ff9900")
require("hop").setup()

-- ── Noice ─────────────────────────────────────────────────────────────────
require("noice").setup({
  -- Route LSP hover/signature markdown through Noice's renderer (Treesitter
  -- highlighting). Without these, :checkhealth noice warns that the two
  -- vim.lsp.util functions aren't handled by Noice.
  lsp = {
    override = {
      ["vim.lsp.util.convert_input_to_markdown_lines"] = true,
      ["vim.lsp.util.stylize_markdown"]                = true,
    },
  },
  history = {
    view = "popup",
    opts = { enter = true, format = "details" },
    filter = {
      any = {
        { event = "notify" },
        { error = true },
        { warning = true },
        { event = "msg_show", kind = { "" } },
        { event = "lsp", kind = "message" },
      },
    },
  },
})

-- ── Rainbow delimiters ────────────────────────────────────────────────────
local rainbow = require("rainbow-delimiters")
vim.g.rainbow_delimiters = {
  strategy = {
    [""] = rainbow.strategy["global"],
    vim  = rainbow.strategy["local"],
  },
  query = {
    [""] = "rainbow-delimiters",
    lua  = "rainbow-blocks",
  },
  highlight = {
    "RainbowDelimiterRed",    "RainbowDelimiterYellow", "RainbowDelimiterBlue",
    "RainbowDelimiterOrange", "RainbowDelimiterGreen",  "RainbowDelimiterViolet",
    "RainbowDelimiterCyan",
  },
}

-- ── Trouble ───────────────────────────────────────────────────────────────
require("trouble").setup({ use_diagnostic_signs = true })

-- ── Which-key ─────────────────────────────────────────────────────────────
vim.o.timeout    = true
vim.o.timeoutlen = 500
require("which-key").setup()

-- ── Snacks ────────────────────────────────────────────────────────────────
-- Only the terminal and zen modules are enabled -- every other snack
-- (notifier, indent, dashboard, etc.) defaults to off and stays off, so
-- this doesn't touch the existing noice/nvim-notify setup above.
require("snacks").setup({
  terminal = { enabled = true },
  zen      = { enabled = true },
  image = {
    -- snacks hardcodes the command name `mmdc` (mermaid-cli) for Mermaid
    -- rendering; mermaid-rs-renderer's `mmdr` binary is symlinked to that
    -- name (see config/packages/mermaid-rs-renderer.nix) but doesn't
    -- understand mermaid-cli's flags (no `-b`/background, no `-s`/scale),
    -- so its args are overridden here to match mmdr's CLI instead.
    convert = {
      mermaid = function()
        local theme = vim.o.background == "light" and "neutral" or "dark"
        return { "-i", "{src}", "-o", "{file}", "-e", "png", "-t", theme }
      end,
    },
  },
})
-- zen-mode.nvim used to provide this command; kept for muscle memory now
-- that Snacks.zen() replaces it.
vim.api.nvim_create_user_command("ZenMode", function() Snacks.zen() end, {})

-- ── Claude Code ───────────────────────────────────────────────────────────
require("claudecode").setup({ terminal = { provider = "snacks" } })

-- ── DAP UI ────────────────────────────────────────────────────────────────
require("dapui").setup()

-- ── LSP ───────────────────────────────────────────────────────────────────
-- Attach common keymaps whenever an LSP connects to a buffer.
vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(ev)
    local function map(mode, key, fn, desc)
      vim.keymap.set(mode, key, fn, { buffer = ev.buf, desc = desc })
    end
    map("n", "gd",         vim.lsp.buf.definition,     "Go to definition")
    map("n", "K",          vim.lsp.buf.hover,          "Hover")
    map("n", "<leader>ca", vim.lsp.buf.code_action,    "Code action")
    map("n", "<leader>rn", vim.lsp.buf.rename,         "Rename")
    map("n", "gr",         vim.lsp.buf.references,     "References")
    map("n", "gi",         vim.lsp.buf.implementation, "Implementation")
  end,
})

vim.lsp.config('tailwindcss', {
  filetypes = {
    "css", "scss", "sass", "html",
    "javascript", "javascriptreact", "typescript", "typescriptreact",
  },
  root_dir = function(bufnr)
    return vim.fs.root(bufnr, {
      "tailwind.config.js", "tailwind.config.ts",
      "tailwind.config.cjs", "tailwind.config.mjs",
    })
  end,
})

vim.lsp.config('cssls', {
  settings = {
    css  = { validate = true, lint = { unknownAtRules = "ignore" } },
    scss = { validate = true, lint = { unknownAtRules = "ignore" } },
  },
})

vim.lsp.config('html', {
  filetypes = { "html", "javascriptreact", "typescriptreact" },
})

vim.lsp.config('jsonls', {
  settings = {
    json = {
      schemas = {
        { fileMatch = { "package.json" },                      url = "https://json.schemastore.org/package.json" },
        { fileMatch = { "tsconfig.json", "tsconfig.*.json" }, url = "https://json.schemastore.org/tsconfig.json" },
        { fileMatch = { ".eslintrc", ".eslintrc.json" },       url = "https://json.schemastore.org/eslintrc.json" },
        { fileMatch = { "next.config.js" },                    url = "https://json.schemastore.org/next.json" },
      },
    },
  },
})

vim.lsp.config('eslint', {
  settings = { workingDirectory = { mode = "auto" } },
})

vim.lsp.enable({ 'tailwindcss', 'cssls', 'html', 'jsonls', 'eslint', 'rust_analyzer' })

require("typescript-tools").setup({
  settings = {
    tsserver_file_preferences = {
      includeInlayParameterNameHints                        = "all",
      includeInlayParameterNameHintsWhenArgumentMatchesName = false,
      includeInlayFunctionParameterTypeHints                = true,
      includeInlayVariableTypeHints                         = true,
      includeInlayPropertyDeclarationTypeHints              = true,
      includeInlayFunctionLikeReturnTypeHints               = true,
      includeInlayEnumMemberValueHints                      = true,
    },
  },
})

-- ── Obsidian ──────────────────────────────────────────────────────────────
-- pcall: vaults may not exist on this machine (e.g. Dropbox not synced)
pcall(require("obsidian").setup, {
  workspaces = {
    { name = "personal", path = "~/Documents/Personal/Dropbox/FrederickDocuments/MarkDownDocuments.personal/personal-vault" },
    { name = "work",     path = "~/Documents/Personal/Dropbox/FrederickDocuments/MarkDownDocuments.work" },
  },
  daily_notes     = { folder = "journal/daily",  date_format = "%Y-%m-%d", alias_format = "%B %-d, %Y",         template = "daily-note.md" },
  templates       = { subdir = "templates", date_format = "%Y-%m-%d", time_format = "%H:%M" },
  legacy_commands = false,
  note_id_func    = function(title)
    local suffix = title and title:gsub(" ", "-"):gsub("[^A-Za-z0-9-]", ""):lower()
      or (function()
           local s = ""
           for _ = 1, 4 do s = s .. string.char(math.random(65, 90)) end
           return s
         end)()
    return tostring(os.time()) .. "-" .. suffix
  end,
})

-- ── Keymaps ───────────────────────────────────────────────────────────────
local map = vim.keymap.set

-- Line numbers / whitespace
map("n", "<F2>",        ":let [&nu, &rnu] = [!&rnu, &nu+&rnu==1]<cr>", { desc = "Toggle line numbers" })
map("n", "<F3>",        ":set list!<CR>",                               { desc = "Toggle show whitespace" })
map("n", "<leader>dtw", ":%s/\\s\\+$//e<cr>",                          { desc = "Delete trailing whitespace" })

-- Hop
map({"n","v"}, "<leader>h", "<cmd>lua require'hop'.hint_words()<cr>", { desc = "Hop Anywhere" })

-- Trouble
map("n", "<leader>xx", ":Trouble diagnostics toggle<CR>",               { desc = "Toggle diagnostics" })
map("n", "<leader>xd", ":Trouble diagnostics toggle filter.buf=0<CR>", { desc = "Toggle document diagnostics" })
map("n", "<leader>xq", ":Trouble quickfix toggle<CR>",                  { desc = "Toggle quickfix list" })
map("n", "<leader>xl", ":Trouble loclist toggle<CR>",                   { desc = "Toggle location list" })
map("n", "<leader>xt", ":Trouble todo toggle<CR>",                      { desc = "Toggle todos list" })
map("n", "<leader>xh", ":lua vim.diagnostic.hide()<CR>",               { desc = "Hide diagnostics" })
map("n", "<leader>xs", ":lua vim.diagnostic.show()<CR>",               { desc = "Show diagnostics" })

-- Snacks terminal
map("n", "<leader>T", function() Snacks.terminal.toggle() end, { desc = "Toggle terminal" })

-- Claude Code
map("n", "<leader>ac", "<cmd>ClaudeCode<cr>",            { desc = "Toggle Claude" })
map("n", "<leader>af", "<cmd>ClaudeCodeFocus<cr>",       { desc = "Focus Claude" })
map("n", "<leader>ar", "<cmd>ClaudeCode --resume<cr>",   { desc = "Resume Claude" })
map("n", "<leader>aC", "<cmd>ClaudeCode --continue<cr>", { desc = "Continue Claude" })
map("n", "<leader>am", "<cmd>ClaudeCodeSelectModel<cr>", { desc = "Select Claude model" })
map("n", "<leader>ab", "<cmd>ClaudeCodeAdd %<cr>",       { desc = "Add buffer to Claude" })
map("v", "<leader>as", "<cmd>ClaudeCodeSend<cr>",        { desc = "Send selection to Claude" })
map("n", "<leader>aa", "<cmd>ClaudeCodeDiffAccept<cr>",  { desc = "Accept Claude diff" })
map("n", "<leader>ad", "<cmd>ClaudeCodeDiffDeny<cr>",    { desc = "Reject Claude diff" })

-- Rename (LSP built-in)
map({"n","v"}, "<leader>cn", vim.lsp.buf.rename, { desc = "Rename" })

-- Symbols outline
map("n", "<leader>cs", "<cmd>Outline<cr>", { desc = "Symbols Outline" })

-- Obsidian
-- legacy_commands = false above, so these must use the unified `:Obsidian
-- <subcommand>` form; the old `ObsidianXxx` commands no longer exist.
-- Nothing else starts with <leader>ot, so it fires at once with no Enter or wait.
map("n", "<leader>on",  "<cmd>Obsidian new<cr>",          { desc = "New note" })
map("n", "<leader>oo",  "<cmd>Obsidian open<cr>",         { desc = "Open in Obsidian" })
map("n", "<leader>ob",  "<cmd>Obsidian backlinks<cr>",    { desc = "Backlinks" })
map("n", "<leader>oi",  "<cmd>Obsidian template<cr>",     { desc = "Insert template" })
map("n", "<leader>op",  "<cmd>Obsidian paste_img<cr>",    { desc = "Paste image" })
map("n", "<leader>or",  "<cmd>Obsidian rename<cr>",       { desc = "Rename note" })
map("n", "<leader>od",  "<cmd>Obsidian dailies<cr>",      { desc = "Daily notes" })
map("n", "<leader>ot",  "<cmd>Obsidian today<cr>",        { desc = "Today's note" })
map("n", "<leader>oy",  "<cmd>Obsidian yesterday<cr>",    { desc = "Yesterday's note" })
map("n", "<leader>om",  "<cmd>Obsidian tomorrow<cr>",     { desc = "Tomorrow's note" })
map("n", "<leader>of",  "<cmd>Obsidian quick_switch<cr>", { desc = "Quick switch notes" })
map("n", "<leader>os",  "<cmd>Obsidian search<cr>",       { desc = "Search notes" })
map("n", "<leader>ol",  "<cmd>Obsidian links<cr>",        { desc = "Collect links" })
map("n", "<leader>og",  "<cmd>Obsidian tags<cr>",         { desc = "Show tags" })
-- <leader>ow (ObsidianWeek) dropped: weekly notes were removed from
-- obsidian.nvim upstream; there's no subcommand to map it to anymore.

-- Custom: run external command on visual selection
map("v", "<leader>H", function()
  local arg = table.concat(vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos(".")), " ")
  vim.cmd("vert new | setlocal buftype=nofile bufhidden=wipe nobuflisted")
  -- local cmd = "Xinv-patch download --force --filename /dev/stdout --patch-id " .. arg
  -- vim.cmd("0r !" .. cmd)
end, { desc = "Run external cmd on selection → vert split", silent = true })
