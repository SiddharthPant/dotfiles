-- Neovim 0.13+ port of ~/.vimrc, plus LSP, completion, formatting and treesitter via vim.pack.

vim.g.mapleader = ' '
vim.g.maplocalleader = ','

-- 0.12's experimental message/cmdline UI: no "Press ENTER" prompts, highlighted cmdline, pager buffer.
require('vim._core.ui2').enable({})

-- Detection must be registered before the BufReadPost autocmd below, which reads 'filetype'.
vim.cmd('filetype plugin indent on')

local function minijinja_root(path)
  local root = vim.fs.root(path, 'Cargo.toml')
  if not root then return end
  for _, line in ipairs(vim.fn.readfile(vim.fs.joinpath(root, 'Cargo.toml'))) do
    if line:match('^%s*minijinja%s*[.=]') or line:match('^%s*%[.*dependencies%.minijinja%]') then
      return root
    end
  end
end

vim.filetype.add({
  extension = { j2 = 'jinja', jinja2 = 'jinja', pgsql = 'sql', psql = 'sql' },
  pattern = {
    ['.*/templates/.*%.html'] = function(path)
      if minijinja_root(path) then return 'jinja.html' end
    end,
    ['.*%.html%.j2'] = 'jinja.html',
    ['.*%.html%.jinja2?'] = 'jinja.html',
  },
})

-- Appearance
vim.o.number = true
vim.o.relativenumber = true
vim.o.cursorline = true
vim.o.signcolumn = 'yes'
vim.o.listchars = 'tab:^ ,nbsp:¬,extends:»,precedes:«,trail:•'
vim.o.title = true
vim.o.winborder = 'rounded'
vim.o.pumborder = 'rounded'

-- Treesitter supplies 'foldexpr' per buffer; start with everything open and folded lines still highlighted.
vim.o.foldlevelstart = 99
vim.o.foldtext = ''

-- Editing
vim.o.shiftround = true
vim.o.linebreak = true
vim.o.breakindent = true
vim.o.confirm = true
vim.opt.shortmess:append('u')

vim.o.timeoutlen = 400
vim.o.updatetime = 300

vim.o.tabstop = 2
vim.o.shiftwidth = 2
vim.o.softtabstop = -1
vim.o.expandtab = true
vim.opt.iskeyword:append('-')

vim.o.splitbelow = true
vim.o.splitright = true
vim.o.switchbuf = 'useopen,uselast' -- Reuse a visible split for LSP and quickfix jumps.

vim.o.ignorecase = true
vim.o.smartcase = true

vim.o.pumheight = 15
vim.o.wildmode = 'noselect:lastused,full'
vim.o.wildoptions = 'fuzzy,pum'
vim.o.wildignorecase = true
vim.o.wildignore = '.git,.jj,node_modules,target,vendor,dist,*.o,*.swp'

vim.keymap.set('c', '<Up>', function() return vim.fn.wildmenumode() == 1 and '<C-E><Up>' or '<Up>' end, { expr = true })
vim.keymap.set(
  'c',
  '<Down>',
  function() return vim.fn.wildmenumode() == 1 and '<C-E><Down>' or '<Down>' end,
  { expr = true }
)

vim.o.diffopt = vim.o.diffopt .. ',algorithm:histogram,vertical'

-- Backup, swap and undo files stay in Neovim's state dir so they never collide with Vim's ~/.vim ones.
vim.o.undofile = true

-- matchit, editorconfig and gc commenting are built into Neovim; these optional packages ship with it.
vim.cmd.packadd('nohlsearch') -- Clear search highlighting after 'updatetime' or on entering Insert mode.
vim.cmd.packadd('nvim.undotree') -- :Undotree
vim.cmd.packadd('nvim.difftool') -- :DiffTool for directory diffs, replacing vim-dirdiff.

-- Only over SSH, where Neovim would otherwise also try OSC 52 paste, which many terminals block.
if vim.env.SSH_TTY then
  local osc52 = require('vim.ui.clipboard.osc52')
  local function paste()
    return { vim.split(vim.fn.getreg(''), '\n'), vim.fn.getregtype('') }
  end
  vim.g.clipboard = {
    name = 'OSC 52 copy',
    copy = { ['+'] = osc52.copy('+'), ['*'] = osc52.copy('*') },
    paste = { ['+'] = paste, ['*'] = paste },
  }
end

local map = vim.keymap.set

map('n', 'j', function() return vim.v.count == 0 and 'gj' or 'j' end, { expr = true })
map('n', 'k', function() return vim.v.count == 0 and 'gk' or 'k' end, { expr = true })
map('n', 'n', 'nzzzv')
map('n', 'N', 'Nzzzv')
map('n', '<C-d>', '<C-d>zz')
map('n', '<C-u>', '<C-u>zz')
map('n', '<leader>zj', 'zcjzo')
map('n', '<leader>zk', 'zckzo')

map('n', 'J', function()
  local view = vim.fn.winsaveview()
  vim.cmd('normal! ' .. vim.v.count1 .. 'J')
  vim.fn.winrestview(view)
end, { silent = true, desc = 'Join lines without moving the cursor' })

map('x', '<', '<gv')
map('x', '>', '>gv')

map('n', '<leader>th', function()
  vim.wo.list = not vim.wo.list
  vim.notify('Hidden characters ' .. (vim.wo.list and 'enabled' or 'disabled'))
end, { silent = true, desc = 'Toggle hidden characters' })

local system_clipboard_copy = false

map('n', '<leader>tc', function()
  system_clipboard_copy = not system_clipboard_copy
  vim.notify('System clipboard copy ' .. (system_clipboard_copy and 'enabled' or 'disabled'))
end, { silent = true, desc = 'Toggle copying yanks to the system clipboard' })

local function listed_buffers()
  return vim.fn.getbufinfo({ buflisted = 1 })
end

map('n', '<leader>bd', function()
  local current = vim.api.nvim_get_current_buf()
  if vim.bo.modified then
    vim.notify('Buffer has unsaved changes')
    return
  end
  -- Put another buffer in the window first so the window survives the delete.
  if #listed_buffers() == 1 then
    vim.cmd.enew()
  else
    vim.cmd.bnext()
  end
  vim.cmd('bdelete ' .. current)
end, { silent = true, desc = 'Delete buffer, keep window' })

map('n', '<leader>bo', function()
  local current = vim.api.nvim_get_current_buf()
  local closed, modified = 0, 0
  for _, buffer in ipairs(listed_buffers()) do
    if buffer.bufnr ~= current then
      if buffer.changed == 1 then
        modified = modified + 1
      else
        vim.cmd('silent bdelete ' .. buffer.bufnr)
        closed = closed + 1
      end
    end
  end
  local message = ('Closed %d other buffer%s'):format(closed, closed == 1 and '' or 's')
  if modified > 0 then
    message = message .. ('; kept %d modified buffer%s'):format(modified, modified == 1 and '' or 's')
  end
  vim.notify(message)
end, { silent = true, desc = 'Delete other unmodified buffers' })

local group = vim.api.nvim_create_augroup('UserConfig', { clear = true })
local autocmd = function(event, opts)
  vim.api.nvim_create_autocmd(event, vim.tbl_extend('force', { group = group }, opts))
end

local comment_groups = {
  'Comment',
  'SpecialComment',
  'Todo',
  '@comment.todo',
  '@comment.note',
  '@comment.warning',
  '@comment.error',
}

local function italicize_comments()
  for _, name in ipairs(comment_groups) do
    local hl = vim.api.nvim_get_hl(0, { name = name, link = false })
    if next(hl) ~= nil then
      hl.italic = true
      hl.cterm = vim.tbl_extend('force', hl.cterm or {}, { italic = true })
      vim.api.nvim_set_hl(0, name, hl --[[@as vim.api.keyset.highlight]])
    end
  end
end

italicize_comments()
autocmd('ColorScheme', { callback = italicize_comments })

autocmd('CmdlineChanged', { pattern = { ':', '/', '?' }, callback = function() vim.fn.wildtrigger() end })

autocmd({ 'TextYankPost', 'TextPutPost' }, {
  callback = function()
    vim.hl.hl_op()
    local event = vim.v.event
    if system_clipboard_copy and event.operator == 'y' and event.regname ~= '_' then
      vim.fn.setreg('+', event.regcontents, event.regtype)
    end
  end,
})

autocmd('BufReadPost', {
  desc = 'Restore the cursor to its last position',
  callback = function(ev)
    -- Diff and VCS/editing utility buffers should always use their deliberate initial position.
    if vim.wo.diff or vim.tbl_contains({ 'gitcommit', 'gitrebase', 'xxd' }, vim.bo[ev.buf].filetype) then
      return
    end
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- Stop Neovim's built-in sql ftplugin from hijacking <C-c> in insert mode.
vim.g.omni_sql_no_default_maps = 1

autocmd('FileType', { pattern = { 'help', 'qf' }, command = 'nnoremap <buffer> <nowait> q <Cmd>close<CR>' })
autocmd('FileType', { pattern = 'gitcommit', command = 'setlocal spell' })
-- Neovim's built-in sql indent script targets Sybase SQL Anywhere; clear it so treesitter indents SQL.
autocmd('FileType', { pattern = 'sql', command = 'setlocal indentexpr=' })
-- `templ fmt` writes gofmt-style tabs, and Go comments work in both Go code and component bodies.
autocmd(
  'FileType',
  { pattern = 'templ', command = 'setlocal noexpandtab softtabstop=0 shiftwidth=0 commentstring=//\\ %s' }
)

-- Plugins

-- Must exist before vim.pack.add so it also fires on the first install.
autocmd('PackChanged', {
  callback = function(ev)
    local name, kind = ev.data.spec.name, ev.data.kind
    if name == 'nvim-treesitter' and kind == 'update' then
      if not ev.data.active then
        vim.cmd.packadd('nvim-treesitter')
      end
      vim.cmd('TSUpdate')
    end
    if name == 'fff' and (kind == 'install' or kind == 'update') then
      if not ev.data.active then
        vim.cmd.packadd('fff')
      end
      require('fff.download').download_or_build_binary()
    end
  end,
})

local function gh(repo)
  return 'https://github.com/' .. repo
end

vim.pack.add({
  -- File-type icons, picked up by fff, diffview and which-key.
  gh('nvim-tree/nvim-web-devicons'),
  gh('neovim/nvim-lspconfig'),
  gh('mason-org/mason.nvim'),
  gh('WhoIsSethDaniel/mason-tool-installer.nvim'),
  gh('folke/lazydev.nvim'),
  -- Release tags ship a prebuilt fuzzy matcher; a branch would need a Rust build.
  { src = gh('saghen/blink.cmp'), version = vim.version.range('1.*') },
  gh('stevearc/conform.nvim'),
  { src = gh('nvim-treesitter/nvim-treesitter'), version = 'main' },
  gh('j-hui/fidget.nvim'),
  gh('folke/which-key.nvim'),
  gh('folke/flash.nvim'),
  gh('nvim-mini/mini.files'),
  gh('dmtrKovalenko/fff'),
  gh('lewis6991/gitsigns.nvim'),
  gh('dlyongemallo/diffview-plus.nvim'),
  gh('NeogitOrg/neogit'),
})

-- Notifications and LSP progress in a corner overlay, instead of the message area.
require('fidget').setup({ notification = { override_vim_notify = true } })

-- Treesitter

vim.g.query_lint_on = { 'BufEnter', 'BufWrite' }

local parsers = {
  'bash',
  'css',
  'fish',
  'git_config',
  'gitcommit',
  'go',
  'gomod',
  'gosum',
  'gowork',
  'html',
  'javascript',
  'jinja',
  'json',
  'luadoc',
  'python',
  'rust',
  'sql',
  'templ',
  'toml',
  'tsx',
  'typescript',
  'yaml',
}
require('nvim-treesitter').install(parsers)

autocmd('FileType', {
  callback = function(ev)
    local lang = vim.treesitter.language.get_lang(ev.match)
    if not lang or not pcall(vim.treesitter.start, ev.buf, lang) then
      return
    end
    -- Treesitter indent is experimental, so only fill in where no indent script already applies (e.g. templ).
    if vim.bo[ev.buf].indentexpr == '' and vim.treesitter.query.get(lang, 'indents') then
      vim.bo[ev.buf].indentexpr = require('nvim-treesitter').indentexpr
    end
    if vim.treesitter.query.get(lang, 'folds') then
      vim.wo[0][0].foldmethod = 'expr'
      vim.wo[0][0].foldexpr = vim.treesitter.foldexpr
    end
  end,
})

-- Completion

vim.g.autocomplete = true

require('blink.cmp').setup({
  keymap = {
    preset = 'default',
    ['<C-n>'] = { 'show', 'select_next', 'fallback' },
  },
  completion = {
    menu = {
      auto_show = function() return vim.g.autocomplete end,
      draw = {
        treesitter = { 'lsp' },
        columns = { { 'kind_icon' }, { 'label', 'label_description', gap = 1 }, { 'source_name' } },
      },
    },
    list = { selection = { preselect = false, auto_insert = true } },
    documentation = { auto_show = true, auto_show_delay_ms = 200 },
  },
  sources = {
    default = { 'lsp', 'path', 'buffer' },
    per_filetype = { lua = { inherit_defaults = true, 'lazydev' } },
    providers = {
      lazydev = { name = 'LazyDev', module = 'lazydev.integrations.blink', score_offset = 100 },
      lsp = {
        transform_items = function(_, items)
          return vim.tbl_filter(
            function(item) return item.kind ~= vim.lsp.protocol.CompletionItemKind.Snippet end,
            items
          )
        end,
      },
    },
  },
  signature = { enabled = true },
  -- The command line keeps the native wildmenu, which the CmdlineChanged autocmd opens as you type.
  cmdline = { enabled = false },
  fuzzy = { implementation = 'prefer_rust_with_warning' },
})

map('n', '<leader>ta', function()
  vim.g.autocomplete = not vim.g.autocomplete
  vim.notify('Autocomplete ' .. (vim.g.autocomplete and 'enabled' or 'disabled'))
end, { desc = 'Toggle completion menu auto-show' })

-- LSP

require('lazydev').setup({
  library = {
    { path = '${3rd}/luv/library', words = { 'vim%.uv' } },
  },
})

vim.lsp.config('*', {
  capabilities = require('blink.cmp').get_lsp_capabilities({
    textDocument = { completion = { completionItem = { snippetSupport = false } } },
  }),
})

require('mason').setup()

-- Mason records the corresponding nvim-lspconfig name in each server's registry entry.
local registry = require('mason-registry')
local function enable_server(pkg)
  local name = vim.tbl_get(pkg.spec, 'neovim', 'lspconfig')
  if name and name ~= 'stylua' and vim.lsp.config[name] then
    vim.lsp.enable(name)
  end
end
for _, name in ipairs(registry.get_installed_package_names()) do
  -- A package can outlive its registry entry.
  local ok, pkg = pcall(registry.get_package, name)
  if ok then enable_server(pkg) end
end
registry:on('package:install:success', vim.schedule_wrap(enable_server))

require('mason-tool-installer').setup({
  ensure_installed = {
    'basedpyright',
    'bash-language-server',
    'css-lsp',
    'html-lsp',
    'json-lsp',
    'lua-language-server',
    'postgres-language-server',
    'rust-analyzer',
    'sqruff',
    'tombi',
    'typescript-language-server',
    'yaml-language-server',
    'prettier',
    'shfmt',
    'stylua',
  },
})

-- These servers come from PATH. Project-local mise pins keep templ in sync with the generated code.
vim.lsp.enable({ 'gopls', 'templ', 'ruff', 'golangci_lint_ls' })

vim.lsp.config('gopls', {
  settings = {
    gopls = {
      -- staticcheck stays at gopls's default subset: golangci-lint runs the full suite,
      -- and enabling it here too would report every finding twice.
      semanticTokens = true,
      -- Shown only while inlay hints are toggled on with <leader>ti.
      hints = {
        assignVariableTypes = true,
        compositeLiteralFields = true,
        compositeLiteralTypes = true,
        constantValues = true,
        functionTypeParameters = true,
        parameterNames = true,
        rangeVariableTypes = true,
      },
      -- "run test" is the only lens gopls leaves off; generate, tidy and upgrade are on already.
      codelenses = { test = true },
    },
  },
})

local inline_diagnostics = { source = 'if_many', spacing = 2 }
vim.diagnostic.config({
  severity_sort = true,
  underline = { severity = vim.diagnostic.severity.ERROR },
  virtual_text = inline_diagnostics,
  float = { source = 'if_many' },
})

map('n', '<leader>td', function()
  local focused = not vim.diagnostic.config().virtual_lines
  vim.diagnostic.config({
    virtual_text = not focused and inline_diagnostics or false,
    virtual_lines = focused and { current_line = true, source = 'if_many', overflow = 'wrap' } or false,
  })
  vim.notify(focused and 'Diagnostics below the current line' or 'Inline diagnostics')
end, { desc = 'Toggle current-line diagnostics' })

-- Neovim already maps grn, gra, grr, gri, grt, gO, K, [d and ]d, and highlights LSP document colors.
autocmd('LspAttach', {
  callback = function(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    map('n', 'gd', vim.lsp.buf.definition, { buf = ev.buf, desc = 'Go to definition' })
    map('n', 'gD', vim.lsp.buf.declaration, { buf = ev.buf, desc = 'Go to declaration' })
    -- basedpyright gives the richer hover for Python.
    if client.name == 'ruff' then
      client.server_capabilities.hoverProvider = false
    end
    -- Lenses such as "run test" and "go mod tidy"; grx runs the one on the cursor line.
    if client.name == 'gopls' then
      vim.lsp.codelens.enable(true, { bufnr = ev.buf })
    end
  end,
})

map('n', '<leader>ti', function()
  local enabled = not vim.lsp.inlay_hint.is_enabled({ bufnr = 0 })
  vim.lsp.inlay_hint.enable(enabled, { bufnr = 0 })
  vim.notify('Inlay hints ' .. (enabled and 'enabled' or 'disabled'))
end, { desc = 'Toggle inlay hints' })

-- Formatting

require('conform').setup({
  formatters_by_ft = {
    lua = { 'stylua' },
    go = { 'goimports' },
    templ = { 'templ' },
    python = { 'ruff_organize_imports', 'ruff_format' },
    rust = { 'rustfmt' },
    javascript = { 'prettier' },
    typescript = { 'prettier' },
    javascriptreact = { 'prettier' },
    typescriptreact = { 'prettier' },
    css = { 'prettier' },
    html = { 'prettier' },
    json = { 'prettier' },
    yaml = { 'prettier' },
    markdown = { 'prettier' },
    sh = { 'shfmt' },
    bash = { 'shfmt' },
    fish = { 'fish_indent' },
    sql = { 'sqruff', lsp_format = 'never' },
    toml = { 'tombi' },
  },
  formatters = {
    sqruff = {
      stdin = true,
      args = function(_, ctx)
        if ctx.filename ~= '' then
          return { 'fix', '--stdin-filename', '$FILENAME', '-' }
        end
        return { 'fix', '-' }
      end,
    },
  },
  default_format_opts = { lsp_format = 'fallback' },
})
vim.o.formatexpr = require('conform').formatexpr

map(
  { 'n', 'x' },
  '<leader>cf',
  function() require('conform').format({ async = true }) end,
  { desc = 'Format buffer or selection' }
)

-- Navigation and editing

map('n', '<A-h>', '<C-w>h', { desc = 'Move to left split' })
map('n', '<A-j>', '<C-w>j', { desc = 'Move to split below' })
map('n', '<A-k>', '<C-w>k', { desc = 'Move to split above' })
map('n', '<A-l>', '<C-w>l', { desc = 'Move to right split' })
map('n', '<leader>tw', function()
  local cur = vim.api.nvim_get_current_win()
  if vim.api.nvim_win_get_config(cur).relative ~= '' then return end
  local layout = vim.fn.winlayout()
  local kind, children = layout[1], layout[2]
  if kind == 'leaf' or type(children) ~= 'table' then return end
  local cmd = kind == 'row' and 'J' or 'L'
  for _, child in ipairs(children) do
    local win = child[2]
    if child[1] == 'leaf' and type(win) == 'number' then
      vim.api.nvim_set_current_win(win)
      vim.cmd.wincmd(cmd)
    end
  end
  vim.cmd.wincmd('=')
  vim.api.nvim_set_current_win(cur)
end, { desc = 'Toggle split orientation' })

local files = require('mini.files')
files.setup({
  options = { use_as_default_explorer = false },
  windows = { preview = true },
})
local function open_files()
  local path = vim.api.nvim_buf_get_name(0)
  files.open(vim.uv.fs_stat(path) and path or nil, false)
end

map('n', '-', function()
  if files.get_explorer_state() then return files.go_out() end
  open_files()
end, { desc = 'Open parent directory' })
map('n', '<leader>e', function()
  if files.close() == nil then files.open(nil, false) end
end, { desc = 'Toggle file explorer' })

require('fff').setup({
  layout = {
    anchor = 'bottom',
    width = 1,
    height = 0.4,
    prompt_position = 'bottom',
    preview_position = 'right',
  },
})

map('n', '<leader><Space>', function() require('fff').find_files() end, { desc = 'Find file' })
map('n', '<leader>/', function() require('fff').live_grep() end, { desc = 'Live grep' })
map(
  { 'n', 'x' },
  '<leader>?',
  function() require('fff').live_grep_under_cursor() end,
  { desc = 'Grep word or selection' }
)

vim.api.nvim_create_user_command('Oldfiles', function(opts)
  local path = opts.args
  if path == '' then return end
  if not vim.uv.fs_stat(path) then
    local matches = vim.fn.matchfuzzy(vim.v.oldfiles, path)
    path = matches[1] or path
  end
  vim.cmd.edit(vim.fn.fnameescape(path))
end, {
  nargs = 1,
  complete = function(arg)
    local recent = vim.tbl_filter(function(f) return vim.uv.fs_stat(f) ~= nil end, vim.v.oldfiles)
    return arg == '' and recent or vim.fn.matchfuzzy(recent, arg)
  end,
  desc = 'Open a recent file',
})

if vim.fn.executable('rg') == 1 then
  vim.o.grepprg = 'rg --vimgrep --smart-case'
  vim.o.grepformat = '%f:%l:%c:%m'
end
autocmd('QuickFixCmdPost', { pattern = '[^l]*', command = 'cwindow' })
autocmd('QuickFixCmdPost', { pattern = 'l*', command = 'lwindow' })

map('n', '<leader><BS>', ':buffer ', { desc = 'Find buffer' })
map('n', '<leader>fh', ':help ', { desc = 'Find help tag' })
map('n', '<leader>fo', ':Oldfiles ', { desc = 'Find recent file' })
map('n', '<leader>fd', vim.diagnostic.setloclist, { desc = 'Diagnostics in buffer' })
map('n', '<leader>fD', vim.diagnostic.setqflist, { desc = 'Diagnostics in workspace' })
map('n', '<leader>fs', vim.lsp.buf.document_symbol, { desc = 'Symbols in buffer' })
map('n', '<leader>fS', vim.lsp.buf.workspace_symbol, { desc = 'Symbols in workspace' })

map('n', '<leader>u', '<Cmd>Undotree<CR>', { desc = 'Toggle undo tree' })

-- f/t/;/, keep their Vim behaviour; flash only owns its own keys.
require('flash').setup({ modes = { char = { enabled = false } } })
map({ 'n', 'x', 'o' }, 's', function() require('flash').jump() end, { desc = 'Flash jump' })
map({ 'n', 'x', 'o' }, 'S', function() require('flash').treesitter() end, { desc = 'Flash treesitter select' })
map('o', 'r', function() require('flash').remote() end, { desc = 'Flash remote operation' })
map({ 'o', 'x' }, 'R', function() require('flash').treesitter_search() end, { desc = 'Flash treesitter search' })
map('c', '<C-s>', function() require('flash').toggle() end, { desc = 'Toggle flash labels in search' })

-- Git

require('gitsigns').setup({
  on_attach = function(buf)
    local gs = require('gitsigns')
    local function bmap(mode, lhs, rhs, desc)
      map(mode, lhs, rhs, { buf = buf, desc = desc })
    end
    -- In diff mode ]c/[c keep their built-in meaning.
    bmap('n', ']c', function()
      if vim.wo.diff then
        vim.cmd.normal({ ']c', bang = true })
      else
        gs.nav_hunk('next')
      end
    end, 'Next hunk')
    bmap('n', '[c', function()
      if vim.wo.diff then
        vim.cmd.normal({ '[c', bang = true })
      else
        gs.nav_hunk('prev')
      end
    end, 'Previous hunk')
    bmap('n', '<leader>gs', gs.stage_hunk, 'Stage or unstage hunk')
    bmap('n', '<leader>gr', gs.reset_hunk, 'Reset hunk')
    bmap(
      'x',
      '<leader>gs',
      function() gs.stage_hunk({ vim.fn.line('.'), vim.fn.line('v') }) end,
      'Stage selected lines'
    )
    bmap(
      'x',
      '<leader>gr',
      function() gs.reset_hunk({ vim.fn.line('.'), vim.fn.line('v') }) end,
      'Reset selected lines'
    )
    bmap('n', '<leader>go', gs.preview_hunk_inline, 'Preview hunk inline')
    bmap('n', '<leader>gD', function()
      if vim.wo.diff then return end
      -- Put the diff immediately before its source so closing it returns to the same layout.
      vim.cmd('-tab split')
      gs.diffthis()
    end, 'Diff current file against index in a new tab')
    bmap('n', '<leader>gb', function() gs.blame_line({ full = true }) end, 'Blame line')
    bmap('n', '<leader>gL', gs.toggle_current_line_blame, 'Toggle inline blame')
    bmap({ 'o', 'x' }, 'ih', gs.select_hunk, 'Select hunk')
  end,
})

local close_diffview = '<Cmd>DiffviewClose<CR>'
require('diffview').setup({
  -- Tried first, so colocated jj repos show jj changes; plain git repos still work.
  preferred_adapter = 'jj',
  keymaps = {
    view = { { 'n', 'q', close_diffview, { desc = 'Close Diffview' } } },
    file_panel = { { 'n', 'q', close_diffview, { desc = 'Close Diffview' } } },
    file_history_panel = { { 'n', 'q', close_diffview, { desc = 'Close Diffview' } } },
  },
})
map('n', '<leader>gd', '<Cmd>DiffviewToggle<CR>', { desc = 'Toggle Diffview' })
map('n', '<leader>gh', '<Cmd>DiffviewFileHistory %<CR>', { desc = 'File history' })
map('x', '<leader>gh', ':DiffviewFileHistory<CR>', { desc = 'History of selected lines' })

require('neogit').setup({ integrations = { diffview = true } })
map('n', '<leader>gg', '<Cmd>Neogit<CR>', { desc = 'Neogit status' })

-- Build

local last_build = vim.fn.executable('mise') == 1 and 'mise lint' or 'make'
local function build(command)
  if not command or vim.trim(command) == '' then return end
  last_build = command
  if vim.bo.buftype == 'quickfix' then vim.cmd.wincmd('p') end
  -- Keep the current compiler's errorformat and restore its makeprg after this run.
  local buf = vim.api.nvim_get_current_buf()
  local previous = vim.bo[buf].makeprg
  vim.bo[buf].makeprg = command
  local ok, err = pcall(vim.cmd.make, { bang = true })
  vim.bo[buf].makeprg = previous
  if not ok then error(err) end
  vim.cmd.cwindow()
end

map('n', '<leader>cc', function()
  vim.ui.input({ prompt = 'Build: ', default = last_build, completion = 'shellcmd' }, build)
end, { desc = 'Run a build command' })
map('n', '<leader>cr', function() build(last_build) end, { desc = 'Repeat last build' })

-- Sessions

-- Only a plain interactive launch should load or overwrite the folder's session.
vim.o.sessionoptions = 'buffers,curdir,folds,tabpages,winsize'
local session_dir = vim.fn.stdpath('state') .. '/sessions/'
local read_stdin = false
local session_deleted = false

local function session_file()
  -- A directory listing uses :bcd. Keep its session with the project.
  return session_dir .. vim.fn.getcwd(-1, -1):gsub('[/\\:]', '%%') .. '.vim'
end

local function session_enabled()
  -- :restart clears the live argument list before VimLeavePre.
  return #vim.v.argf == 0 and not read_stdin and not session_deleted and not vim.list_contains(vim.v.argv, '--headless')
end

local function save_session()
  if not session_enabled() or vim.g.SessionLoad then return end
  if vim.v.exitreason == 'restart' or vim.v.exitreason == 'restart!' then return end
  local has_file, plugin_buffers = false, {}
  for _, buffer in ipairs(listed_buffers()) do
    if vim.bo[buffer.bufnr].buftype ~= '' then
      table.insert(plugin_buffers, buffer.bufnr)
    elseif buffer.name ~= '' then
      has_file = true
    end
  end
  if not has_file then return end
  -- mksession already skips plugin windows (Neogit, Diffview), but 'buffers' would still list
  -- their buffers and bring them back empty; they are unlisted just for the write, without autocmds.
  vim.fs.mkdir(session_dir, { parents = true })
  local eventignore = vim.o.eventignore
  vim.o.eventignore = 'all'
  for _, bufnr in ipairs(plugin_buffers) do
    vim.bo[bufnr].buflisted = false
  end
  pcall(vim.api.nvim_command, 'mksession! ' .. vim.fn.fnameescape(session_file()))
  for _, bufnr in ipairs(plugin_buffers) do
    vim.bo[bufnr].buflisted = true
  end
  vim.o.eventignore = eventignore
end

autocmd('StdinReadPre', { callback = function() read_stdin = true end })
autocmd('VimEnter', {
  nested = true, -- so the restored buffers get filetype, treesitter and LSP like any other
  callback = function()
    -- :restart restores its own snapshot after VimEnter. :restart! deliberately skips it.
    if vim.v.startreason ~= 'normal' or vim.v.this_session ~= '' then return end
    local file = session_file()
    if not (session_enabled() and vim.uv.fs_stat(file)) then return end
    vim.cmd('silent! source ' .. vim.fn.fnameescape(file))
    -- A tab that only held plugin windows (Neogit and Diffview open in their own) comes back empty.
    for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
      local empty = vim.iter(vim.api.nvim_tabpage_list_wins(tab)):all(function(win)
        return vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win)) == ''
      end)
      if empty and #vim.api.nvim_list_tabpages() > 1 then
        vim.cmd.tabclose(vim.api.nvim_tabpage_get_number(tab))
      end
    end
  end,
})
-- SIGHUP skips VimLeavePre, so keep the session current while editing.
autocmd({ 'BufEnter', 'FocusLost', 'VimLeavePre' }, { callback = save_session })

-- Saving stops too, or the next BufEnter would write the session straight back.
vim.api.nvim_create_user_command('SessionDelete', function()
  session_deleted = true
  local removed = os.remove(session_file())
  vim.notify((removed and 'Deleted the session for ' or 'No session for ') .. vim.fn.getcwd(-1, -1))
end, { desc = "Delete this folder's session and stop saving it until Neovim restarts" })

require('which-key').setup({
  spec = {
    { '<leader>b', group = 'buffer' },
    { '<leader>c', group = 'code' },
    { '<leader>f', group = 'find' },
    { '<leader>g', group = 'git' },
    { '<leader>t', group = 'toggle' },
    { '<leader>z', group = 'fold' },
    { 'gr', group = 'lsp' },
  },
})
