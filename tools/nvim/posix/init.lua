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
vim.o.termguicolors = true
vim.cmd.colorscheme('lunaperche')
-- Set after the colorscheme, which may reset 'background'.
vim.o.background = 'dark'

vim.o.number = true
vim.o.relativenumber = true
vim.o.cursorline = true
vim.o.signcolumn = 'yes'
vim.o.showmatch = true
vim.o.listchars = 'tab:^ ,nbsp:¬,extends:»,precedes:«,trail:•'
vim.o.title = true
vim.o.titlestring = "nvim — %{pathshorten(fnamemodify(getcwd(), ':~'))}"
vim.o.laststatus = 2
vim.o.statusline =
  '%f %m%=%(%{%v:lua.vim.diagnostic.status()%} %)%y %{&fileencoding ==# "" ? &encoding : &fileencoding}'
vim.o.winborder = 'rounded'

-- Treesitter supplies 'foldexpr' per buffer; start with everything open and folded lines still highlighted.
vim.o.foldlevelstart = 99
vim.o.foldtext = ''

-- Editing
vim.o.backspace = 'indent,eol,start'
vim.o.autoindent = true
vim.o.shiftround = true
vim.o.linebreak = true
vim.o.breakindent = true
vim.o.confirm = true
vim.o.autoread = true
vim.o.hidden = true
vim.o.mouse = 'a'
vim.o.history = 10000

vim.o.timeout = true
vim.o.timeoutlen = 400
vim.o.ttimeoutlen = 10
vim.o.updatetime = 300

vim.o.tabstop = 2
vim.o.shiftwidth = 2
vim.o.softtabstop = -1
vim.o.expandtab = true
vim.o.smarttab = true
vim.opt.iskeyword:append('-')

vim.o.splitbelow = true
vim.o.splitright = true
vim.o.switchbuf = 'useopen,uselast' -- Reuse a visible split for LSP and quickfix jumps.

vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.incsearch = true
vim.o.hlsearch = true
vim.o.wrapscan = true

-- blink.cmp drives insert completion; these still shape native <C-n>/<C-p>, which blink falls back to.
vim.o.complete = '.^5,w^5,b^5,u^5'
vim.o.completeopt = 'menu,noselect,popup,fuzzy'
vim.o.pumheight = 15

vim.keymap.set(
  'i',
  '<Tab>',
  function() return vim.fn.pumvisible() == 1 and '<C-n>' or '<Tab>' end,
  { expr = true, silent = true }
)
vim.keymap.set(
  'i',
  '<S-Tab>',
  function() return vim.fn.pumvisible() == 1 and '<C-p>' or '<S-Tab>' end,
  { expr = true, silent = true }
)

vim.o.wildmenu = true
vim.o.wildmode = 'noselect:lastused,full'
vim.o.wildoptions = 'fuzzy,pum'
vim.o.wildignorecase = true
vim.cmd('set wildchar=<Tab> wildcharm=<C-@>') -- <C-@> lets mappings start command-line completion.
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

-- Disable macro recording, keeping follow mode and command/search history.
map('n', 'q', function()
  if vim.t.git_file_diff and vim.wo.diff then vim.cmd.tabclose() end
end)
for _, keys in ipairs({ 'q=', 'q:', 'q/', 'q?' }) do
  map('n', keys, keys)
end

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
autocmd('FileType', { pattern = 'make', command = 'setlocal noexpandtab' })
autocmd('FileType', {
  pattern = { 'yaml', 'yml', 'json', 'lua', 'html', 'jinja.html', 'css', 'javascript', 'typescript' },
  command = 'setlocal tabstop=2 shiftwidth=2 softtabstop=-1 expandtab',
})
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
  -- File-type icons, picked up by fff, fzf-lua, diffview, which-key and render-markdown.
  gh('nvim-tree/nvim-web-devicons'),
  gh('neovim/nvim-lspconfig'),
  gh('jmbuhr/otter.nvim'),
  gh('mason-org/mason.nvim'),
  gh('WhoIsSethDaniel/mason-tool-installer.nvim'),
  gh('folke/lazydev.nvim'),
  gh('rafamadriz/friendly-snippets'),
  -- Release tags ship a prebuilt fuzzy matcher; a branch would need a Rust build.
  { src = gh('saghen/blink.cmp'), version = vim.version.range('1.*') },
  gh('stevearc/conform.nvim'),
  { src = gh('nvim-treesitter/nvim-treesitter'), version = 'main' },
  gh('folke/which-key.nvim'),
  gh('folke/flash.nvim'),
  gh('saghen/blink.lib'),
  { src = gh('saghen/blink.pairs'), version = vim.version.range('*') },
  gh('tronikelis/ts-autotag.nvim'),
  gh('nvim-mini/mini.files'),
  gh('dmtrKovalenko/fff'),
  gh('ibhagwan/fzf-lua'),
  { src = gh('nvim-treesitter/nvim-treesitter-textobjects'), version = 'main' },
  gh('lewis6991/gitsigns.nvim'),
  gh('dlyongemallo/diffview-plus.nvim'),
  gh('NeogitOrg/neogit'),
  gh('MeanderingProgrammer/render-markdown.nvim'),
})

-- Treesitter

vim.g.query_lint_on = { 'BufEnter', 'BufWrite' }

local parsers = {
  'bash',
  'css',
  'diff',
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
  'lua',
  'luadoc',
  'markdown',
  'markdown_inline',
  'python',
  'query',
  'rust',
  'sql',
  'templ',
  'toml',
  'tsx',
  'typescript',
  'vim',
  'vimdoc',
  'yaml',
}
require('nvim-treesitter').install(parsers)

autocmd('FileType', {
  callback = function(ev)
    if vim.api.nvim_buf_get_name(ev.buf):match('%.otter%.') then
      return
    end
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
    if vim.treesitter.query.get(lang, 'textobjects') then
      local function bmap(mode, lhs, rhs, desc)
        map(mode, lhs, rhs, { buf = ev.buf, desc = desc })
      end
      for key, capture in pairs({
        af = '@function.outer',
        ['if'] = '@function.inner',
        aa = '@parameter.outer',
        ia = '@parameter.inner',
        ac = '@class.outer',
        ic = '@class.inner',
      }) do
        bmap(
          { 'x', 'o' },
          key,
          function()
            require('nvim-treesitter-textobjects.select').select_textobject(capture, 'textobjects')
          end,
          'Select ' .. capture:sub(2)
        )
      end
      bmap(
        'n',
        '<leader>a',
        function() require('nvim-treesitter-textobjects.swap').swap_next('@parameter.inner') end,
        'Swap argument with next'
      )
      bmap(
        'n',
        '<leader>A',
        function() require('nvim-treesitter-textobjects.swap').swap_previous('@parameter.inner') end,
        'Swap argument with previous'
      )
      for key, method in pairs({
        [']f'] = 'goto_next_start',
        ['[f'] = 'goto_previous_start',
        [']F'] = 'goto_next_end',
        ['[F'] = 'goto_previous_end',
      }) do
        bmap(
          { 'n', 'x', 'o' },
          key,
          function()
            require('nvim-treesitter-textobjects.move')[method]('@function.outer', 'textobjects')
          end,
          method:gsub('_', ' ') .. ' function'
        )
      end
    end
  end,
})

require('nvim-treesitter-textobjects').setup({
  select = { lookahead = true },
  move = { set_jumps = true },
})

-- LSP

require('lazydev').setup({
  library = {
    { path = '${3rd}/luv/library', words = { 'vim%.uv' } },
    { path = 'blink.lib', words = { 'blink%.pairs' } },
  },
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
    'djlint',
    'emmet-language-server',
    'html-lsp',
    'jinja-lsp',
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

vim.lsp.config('sqruff', {
  root_dir = function(buf, on_dir)
    local name = vim.api.nvim_buf_get_name(buf)
    -- Otter buffers stitch fragments with blank lines between host code, which trips sqruff layout rules.
    if name:match('%.otter%.') then return end
    local root = vim.fs.root(buf, { { '.sqruff', '.sqruff.ini', 'sqruff.toml', '.sqlfluff' }, '.git' })
    on_dir(root or vim.fs.dirname(name))
  end,
})

-- Embedded LSPs for Treesitter-injected regions (sqlx queries in Rust, code fences in Markdown,
-- shell steps in YAML, and <style> blocks in HTML/templ/Jinja; skips JS in HTML/templ so Datastar
-- $signal expressions do not trigger false ts_ls errors).
local otter = require('otter')
otter.setup({
  lsp = {
    diagnostic_update_events = { 'BufWritePost', 'InsertLeave' },
  },
})

local otter_targets = {
  rust = { langs = { 'sql' }, diagnostics = true },
  markdown = {
    langs = { 'bash', 'css', 'html', 'javascript', 'json', 'lua', 'python', 'sql', 'toml', 'typescript', 'yaml' },
    diagnostics = false,
  },
  yaml = { langs = { 'bash' }, diagnostics = true },
  html = { langs = { 'css' }, diagnostics = true },
  templ = { langs = { 'css' }, diagnostics = true },
  ['jinja.html'] = { langs = { 'css' }, diagnostics = true },
}

local function activate_otter(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= '' then return end
  if vim.api.nvim_buf_get_name(buf):match('%.otter%.') then return end
  local target = otter_targets[vim.bo[buf].filetype]
  if not target then return end
  vim.api.nvim_buf_call(buf, function()
    otter.activate(target.langs, true, target.diagnostics)
  end)
end

autocmd('FileType', {
  pattern = vim.tbl_keys(otter_targets),
  callback = function(ev)
    -- Run after Treesitter starts on the buffer.
    vim.schedule(function() activate_otter(ev.buf) end)
  end,
})

-- Also activate on save so newly added sqlx queries or code blocks pick up otter automatically.
autocmd('BufWritePost', {
  callback = function(ev)
    if otter_targets[vim.bo[ev.buf].filetype] and not require('otter.keeper').rafts[ev.buf] then
      activate_otter(ev.buf)
    end
  end,
})

map('n', '<leader>co', function() activate_otter(0) end, { desc = 'Activate embedded LSP (otter)' })

-- Tag and attribute completion inside templ components; the templ server only covers the Go side.
vim.lsp.config('html', {
  filetypes = { 'html', 'templ', 'jinja.html' },
  get_language_id = function(_, ft) return ft == 'jinja.html' and 'html' or ft end,
})
vim.lsp.config('emmet_language_server', {
  filetypes = { 'html', 'templ', 'jinja.html' },
  init_options = { includeLanguages = { templ = 'html', ['jinja.html'] = 'html' } },
})

vim.lsp.config('jinja_lsp', {
  filetypes = { 'jinja', 'jinja.html' },
  root_dir = function(buf, on_dir)
    local root = minijinja_root(vim.api.nvim_buf_get_name(buf))
    if root then on_dir(root) end
  end,
  cmd = function(dispatchers, config)
    -- jinja-lsp 0.2.3 ignores lang in initializationOptions and selects Rust only
    -- from Cargo.toml. Keep its metadata in Neovim's temporary directory.
    local root = assert(config.root_dir)
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir)
    vim.fn.writefile({
      '[metadata.jinja-lsp]',
      'templates = ' .. vim.json.encode(vim.fs.joinpath(root, 'templates')),
      'backend = [' .. vim.json.encode(vim.fs.joinpath(root, 'src')) .. ']',
      'template_extensions = ["jinja2"]',
    }, vim.fs.joinpath(dir, 'Cargo.toml'))
    return vim.lsp.rpc.start({ 'jinja-lsp' }, dispatchers, { cwd = dir })
  end,
  handlers = {
    -- jinja-lsp 0.2.3 ignores TemplateBlock definitions in the same file, so block
    -- names warn as undefined until overridden once (and as duplicates after that).
    ['textDocument/publishDiagnostics'] = function(err, result, ctx)
      if result and result.diagnostics and #result.diagnostics > 0 then
        local lines
        local function get_line(lnum)
          if not lines then
            local fname = vim.uri_to_fname(result.uri)
            local bufnr = vim.fn.bufnr(fname)
            if bufnr ~= -1 and vim.api.nvim_buf_is_loaded(bufnr) then
              lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
            elseif vim.uv.fs_stat(fname) then
              lines = vim.fn.readfile(fname)
            else
              lines = {}
            end
          end
          return lines[lnum + 1]
        end
        result.diagnostics = vim.tbl_filter(function(d)
          if d.message ~= 'Undefined variable' and d.message ~= 'Defined in multiple places' then
            return true
          end
          local start = d.range and d.range.start
          local line = start and get_line(start.line)
          if not line then return true end
          local prefix = line:sub(1, start.character)
          return not (prefix:match('{%%[+-]?%s*block%s+$') or prefix:match('{%%[+-]?%s*endblock%s+$'))
        end, result.diagnostics)
      end
      return vim.lsp.diagnostic.on_publish_diagnostics(err, result, ctx)
    end,
  },
})

vim.lsp.config('gopls', {
  settings = {
    gopls = {
      -- staticcheck stays at gopls's default subset: golangci-lint runs the full suite on save,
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

autocmd('LspProgress', {
  callback = function(ev)
    local params = ev.data.params
    local value = params.value
    if type(value) ~= 'table' or not value.kind then return end
    vim.api.nvim_echo({ { value.message or '' } }, false, {
      id = 'lsp.' .. ev.data.client_id .. '.' .. params.token,
      kind = 'progress',
      source = 'vim.lsp',
      title = value.title,
      percent = value.percentage,
      status = value.kind == 'end' and 'success' or 'running',
    })
  end,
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
    -- Renaming an HTML/templ open tag also renames its closing tag.
    if client:supports_method('textDocument/linkedEditingRange') then
      vim.lsp.linked_editing_range.enable(true, { client_id = client.id })
    end
  end,
})

map('n', '<leader>ti', function()
  local enabled = not vim.lsp.inlay_hint.is_enabled({ bufnr = 0 })
  vim.lsp.inlay_hint.enable(enabled, { bufnr = 0 })
  vim.notify('Inlay hints ' .. (enabled and 'enabled' or 'disabled'))
end, { desc = 'Toggle inlay hints' })

-- Completion

vim.g.autocomplete = true

require('blink.cmp').setup({
  keymap = {
    preset = 'default',
    ['<C-n>'] = { 'show', 'select_next', 'fallback' },
  },
  completion = {
    -- Borderless like the native popup menu; blink otherwise inherits 'winborder'.
    menu = {
      auto_show = function() return vim.g.autocomplete end,
      border = 'none',
      draw = {
        treesitter = { 'lsp' },
        -- The source column tells gopls, templ, html and emmet items apart in templ files.
        columns = { { 'kind_icon' }, { 'label', 'label_description', gap = 1 }, { 'source_name' } },
      },
    },
    list = { selection = { preselect = false, auto_insert = true } },
    documentation = { auto_show = true, auto_show_delay_ms = 200, window = { border = 'none' } },
  },
  sources = {
    default = { 'lsp', 'path', 'snippets', 'buffer' },
    per_filetype = { lua = { inherit_defaults = true, 'lazydev' } },
    providers = {
      lazydev = { name = 'LazyDev', module = 'lazydev.integrations.blink', score_offset = 100 },
      snippets = {
        opts = {
          extended_filetypes = { ['jinja.html'] = { 'jinja', 'html' } },
          -- Drop friendly-snippets' generic/MySQL sql.json in favour of our Postgres snippets.
          filter_snippets = function(ft, file)
            return not (ft == 'sql' and file:match('friendly%-snippets'))
          end,
        },
        -- Accept the same snippet from bare "for" or inside an auto-paired {% for %}.
        transform_items = function(ctx, items)
          if vim.bo.filetype ~= 'jinja' and vim.bo.filetype ~= 'jinja.html' then return items end
          local col = ctx.cursor[2]
          local start, _, opener = ctx.line:sub(1, col):find('({[%%{])%s*%w*$')
          local closing = ctx.line:sub(col + 1):match('^%s*[%%}]}')
          if start and closing then
            for _, item in ipairs(items) do
              if item.insertText and vim.startswith(item.insertText, opener) then
                item.textEdit.range.start.character = start - 1
                item.textEdit.range['end'].character = col + #closing
              end
            end
          end
          return items
        end,
      },
      lsp = {
        -- Emmet matches every word, Go identifiers in templ included.
        transform_items = function(_, items)
          for i = #items, 1, -1 do
            local item = items[i]
            if item.client_name == 'emmet_language_server' then
              item.score_offset = (item.score_offset or 0) - 3
            elseif item.client_name == 'jinja_lsp' and item.kind == vim.lsp.protocol.CompletionItemKind.Snippet then
              -- jinja-lsp 0.2.3 sends snippet placeholders as plain text.
              table.remove(items, i)
            end
          end
          return items
        end,
      },
    },
  },
  signature = { enabled = true, window = { border = 'none' } },
  -- The command line keeps the native wildmenu, which the CmdlineChanged autocmd opens as you type.
  cmdline = { enabled = false },
  fuzzy = { implementation = 'prefer_rust_with_warning' },
})

-- Without borders, the docs window needs its own shade to stand apart from the menu beside it.
for _, hl_group in ipairs({ 'BlinkCmpDoc', 'BlinkCmpDocBorder', 'BlinkCmpDocSeparator' }) do
  vim.api.nvim_set_hl(0, hl_group, { bg = '#262626' })
end
-- lunaperche's grey-on-grey selection is easy to lose on a black background.
vim.api.nvim_set_hl(0, 'PmenuSel', { fg = '#ffffff', bg = '#005f87', bold = true })
vim.api.nvim_set_hl(0, 'PmenuMatchSel', { fg = '#ffd7ff', bg = '#005f87', bold = true })

map('n', '<leader>ta', function()
  vim.g.autocomplete = not vim.g.autocomplete
  vim.notify('Autocomplete ' .. (vim.g.autocomplete and 'enabled' or 'disabled'))
end, { desc = 'Toggle completion menu auto-show' })

-- Formatting

require('conform').setup({
  formatters_by_ft = {
    lua = { 'stylua' },
    -- A project with a golangci-lint config gets the formatters it enables there, so saving matches
    -- what its lint step checks. Elsewhere goimports gives gofmt plus import fixing.
    go = function(bufnr)
      local has_config = vim.fs.root(bufnr, { '.golangci.yml', '.golangci.yaml', '.golangci.toml', '.golangci.json' })
      return { has_config and 'golangci-lint' or 'goimports' }
    end,
    templ = { 'templ' },
    python = { 'ruff_organize_imports', 'ruff_format' },
    rust = { 'rustfmt' },
    javascript = { 'prettier' },
    typescript = { 'prettier' },
    javascriptreact = { 'prettier' },
    typescriptreact = { 'prettier' },
    css = { 'prettier' },
    html = { 'prettier' },
    ['jinja.html'] = { 'djlint', lsp_format = 'never' },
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
    djlint = { prepend_args = { '--profile=jinja', '--indent=2' } },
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
  format_on_save = function(buf)
    if vim.g.disable_autoformat or vim.b[buf].disable_autoformat then
      return nil
    end
    return { timeout_ms = 500 }
  end,
})
vim.o.formatexpr = require('conform').formatexpr

map(
  { 'n', 'x' },
  '<leader>cf',
  function() require('conform').format({ async = true }) end,
  { desc = 'Format buffer or selection' }
)
map('n', '<leader>tf', function()
  vim.g.disable_autoformat = not vim.g.disable_autoformat
  vim.notify('Format on save ' .. (vim.g.disable_autoformat and 'disabled' or 'enabled'))
end, { desc = 'Toggle format on save' })

-- Navigation and editing

map('n', '<A-h>', '<C-w>h', { desc = 'Move to left split' })
map('n', '<A-j>', '<C-w>j', { desc = 'Move to split below' })
map('n', '<A-k>', '<C-w>k', { desc = 'Move to split above' })
map('n', '<A-l>', '<C-w>l', { desc = 'Move to right split' })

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

map('n', '<leader><Space>', function() require('fff').find_files() end, { desc = 'Find file' })
map('n', '<leader>/', function() require('fff').live_grep() end, { desc = 'Live grep' })
map(
  { 'n', 'x' },
  '<leader>?',
  function() require('fff').live_grep_under_cursor() end,
  { desc = 'Grep word or selection' }
)

-- fff covers files and grep; fzf-lua picks everything else.
local fzf = require('fzf-lua')
fzf.setup({})
map('n', '<leader><BS>', fzf.buffers, { desc = 'Find buffer' })
map('n', '<leader>fh', fzf.helptags, { desc = 'Find help tag' })
map('n', '<leader>fd', fzf.diagnostics_document, { desc = 'Find diagnostic in buffer' })
map('n', '<leader>fD', fzf.diagnostics_workspace, { desc = 'Find diagnostic in workspace' })
map('n', '<leader>fs', fzf.lsp_document_symbols, { desc = 'Find symbol in buffer' })
map('n', '<leader>fS', fzf.lsp_live_workspace_symbols, { desc = 'Find symbol in workspace' })
map('n', '<leader>fo', fzf.oldfiles, { desc = 'Find recent file' })
map('n', '<leader>fk', fzf.keymaps, { desc = 'Find keymap' })
map('n', '<leader>fc', fzf.commands, { desc = 'Find command' })
map('n', '<leader>fr', fzf.resume, { desc = 'Resume last fzf-lua picker' })

map('n', '<leader>u', '<Cmd>Undotree<CR>', { desc = 'Toggle undo tree' })

-- f/t/;/, keep their Vim behaviour; flash only owns its own keys.
require('flash').setup({ modes = { char = { enabled = false } } })
map({ 'n', 'x', 'o' }, 's', function() require('flash').jump() end, { desc = 'Flash jump' })
map({ 'n', 'x', 'o' }, 'S', function() require('flash').treesitter() end, { desc = 'Flash treesitter select' })
map('o', 'r', function() require('flash').remote() end, { desc = 'Flash remote operation' })
map({ 'o', 'x' }, 'R', function() require('flash').treesitter_search() end, { desc = 'Flash treesitter search' })
map('c', '<C-s>', function() require('flash').toggle() end, { desc = 'Toggle flash labels in search' })

local blink_pairs = require('blink.pairs')
blink_pairs.download():pwait(60000)
-- The brace rule already supplies the outer {}, so pair only the inner character.
local function jinja_pair(char)
  return {
    char,
    cmdline = false,
    when = function(ctx)
      if ctx.ft ~= 'jinja' and ctx.ft ~= 'jinja.html' then return false end
      return (ctx:is_before_cursor('{') and ctx:is_after_cursor('}')) or ctx:is_after_cursor(char .. '}', true)
    end,
  }
end
blink_pairs.setup({
  mappings = { pairs = { ['%'] = { jinja_pair('%') }, ['#'] = { jinja_pair('#') } } },
})

-- Skip the space inserted by blink.pairs even when typing a complete closing delimiter.
for _, char in ipairs({ '%', '#', '}' }) do
  local pair = vim.fn.maparg(char, 'i', false, true).callback
  autocmd('FileType', {
    pattern = { 'jinja', 'jinja.html' },
    callback = function(ev)
      map('i', char, function()
        local col = vim.api.nvim_win_get_cursor(0)[2]
        local line = vim.api.nvim_get_current_line()
        if line:sub(col + 1, col + 3) == ' ' .. char .. '}' then
          return (line:sub(col, col) == ' ' and '<Del>' or '<C-g>U<Right>') .. '<C-g>U<Right>'
        end
        return pair()
      end, { buffer = ev.buf, expr = true })
    end,
  })
end

table.insert(require('ts-autotag.config').config.filetypes, 'jinja.html')

-- Markdown

-- Renders headings, code blocks, tables, lists and links in place in Normal mode; Insert mode and
-- the cursor line show the raw text.
require('render-markdown').setup({
  -- Its heading signs outrank gitsigns in the one-cell sign column and would hide hunk markers.
  sign = { enabled = false },
  -- Nothing here can render LaTeX: there is no latex parser, utftex or latex2text.
  latex = { enabled = false },
})
map('n', '<leader>tm', function()
  local markdown = require('render-markdown')
  markdown.toggle()
  vim.notify('Markdown rendering ' .. (markdown.get() and 'enabled' or 'disabled'))
end, { desc = 'Toggle Markdown rendering' })

-- Git

map('n', '<leader>gc', fzf.git_commits, { desc = 'Search commits' })
map('n', '<leader>gB', fzf.git_branches, { desc = 'Search branches' })
map('n', '<leader>gS', fzf.git_stash, { desc = 'Search stashes' })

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
      vim.t.git_file_diff = true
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

require('neogit').setup({ integrations = { diffview = true, fzf_lua = true } })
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

map(
  'n',
  '<leader>cc',
  function()
    vim.ui.input({ prompt = 'Build: ', default = last_build, completion = 'shellcmd' }, build)
  end,
  { desc = 'Run a build command' }
)
map('n', '<leader>cr', function() build(last_build) end, { desc = 'Repeat last build' })
map('n', ']e', ']q', { remap = true, desc = 'Next quickfix entry' })
map('n', '[e', '[q', { remap = true, desc = 'Previous quickfix entry' })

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
      local empty = vim.iter(vim.api.nvim_tabpage_list_wins(tab)):all(
        function(win)
          return vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win)) == ''
        end
      )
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
