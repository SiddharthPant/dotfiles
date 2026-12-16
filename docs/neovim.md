# Neovim guide

Requires Neovim 0.13 or newer. Leader is `<Space>`.
Press `<Space>` and wait, and which-key lists everything under it.

The [config](../tools/nvim/posix/init.lua) and [plugin pins](../tools/nvim/posix/nvim-pack-lock.json) live together.
`setup-tool install nvim` deploys them to `~/.config/nvim` along with the snippets and Datastar queries.

## Finding (fff and fzf-lua)

| Keys | Action |
|---|---|
| `<leader><Space>` | Find a file with fff |
| `<leader><BS>` | Open buffers, most recent first |
| `<leader>/` | Live grep with fff |
| `<leader>?` | Grep the word under the cursor, or the selection in visual mode |
| `<leader>fh` | Help tags |
| `<leader>fd` / `<leader>fD` | Diagnostics in the buffer / workspace |
| `<leader>fs` / `<leader>fS` | Symbols in the buffer / workspace |
| `<leader>fo` | Recent files |
| `<leader>fk` / `<leader>fc` | Keymaps / commands |
| `<leader>fr` | Reopen the last picker with its query and results |

In fff, use `<C-n>` / `<C-p>` or arrows to move, `<CR>` to open and `<C-s>` / `<C-v>` / `<C-t>` to open in a split, vsplit or tab.
`<Tab>` marks entries and `<C-q>` sends them to quickfix. In live grep, `<S-Tab>` cycles search modes.

The other pickers use fzf-lua.
`<F4>` toggles the preview and `<S-Up>` / `<S-Down>` scroll it. `<F1>` lists every key.
`<A-h>` / `<A-i>` toggle hidden and gitignored files, and `<A-q>` sends the marked entries to the quickfix list.
`:FzfLua` with no argument lists every other picker (LSP symbols, git status, keymaps, ...).

## LSP

Most of these are Neovim defaults; they only do something once a server is attached.

| Keys | Action |
|---|---|
| `K` | Hover docs |
| `gd` / `gD` | Go to definition / declaration |
| `grr` | References |
| `gri` / `grt` | Implementation / type definition |
| `grn` | Rename symbol |
| `gra` | Code action |
| `gO` | Document symbols in the location list |
| `<C-s>` (insert) | Signature help |
| `]d` / `[d` | Next / previous diagnostic |
| `<C-w>d` | Diagnostic under cursor in a float |
| `grx` | Run the code lens on this line |
| `<leader>ti` | Toggle inlay hints |
| `<leader>td` | Switch between inline diagnostics and wrapped messages below the current line |

In current-line mode, pause for 300 ms to see the messages. Signs, underlines and statusline counts stay visible in both modes.
Definition, declaration, implementation and type jumps reuse a split showing the target in the current tab.
Renaming an HTML or templ open tag also renames its closing tag.

`:lsp restart` restarts the servers and `:checkhealth vim.lsp` shows what is attached.
Neovim displays server progress in the message area. Use `:messages` to review notifications.

`:Mason` installs and manages tools independently of mise. Neovim enables installed servers on startup and after installation
when Mason provides a server name and a matching LSP config exists. StyLua runs only as a formatter.

## Go and templ

- Saving a `.go` file runs `golangci-lint fmt` when the project has a golangci-lint config (`.golangci.yml`, `.yaml`, `.toml` or `.json`), which applies the formatters enabled there.
  Otherwise it runs goimports: gofmt plus adding missing and dropping unused imports. `.templ` files run `templ fmt`.
- golangci-lint runs through its language server whenever a Go file is opened or saved, and its findings show up as diagnostics tagged with the linter name (`errcheck`, `staticcheck`, ...).
  It uses the project's `.golangci.yml` when there is one, otherwise its standard set (errcheck, govet, ineffassign, staticcheck, unused).
  For the whole module at once, run `golangci-lint run ./...` from `<leader>cc`.
- gopls keeps its default checks as you type. `<leader>ti` shows parameter names and inferred types inline.
- Code lenses appear as virtual text: "run test" above tests, and tidy or upgrade lines in `go.mod`. `grx` runs the one on the cursor line.
- In `.templ` files the HTML server completes tags and attributes and renames closing tags with opening ones; Go inside `{ ... }` goes through the templ server to gopls.
- Neovim looks for gopls, goimports, golangci-lint and golangci-lint-langserver on `PATH`. The project's mise pin supplies templ so its LSP matches the generated code.

## Completion (blink.cmp)

The menu opens as you type. Blink combines LSP, path, snippet and buffer candidates. The command line uses Neovim's wildmenu.

| Keys | Action |
|---|---|
| `<C-Space>` or `<C-n>` | Open the menu |
| `<Tab>` / `<S-Tab>` | Next / previous item (or snippet field) |
| `<C-y>` | Accept |
| `<C-e>` | Close |
| `<C-k>` | Toggle signature help |
| `<leader>ta` | Toggle auto-showing the menu while typing |

## Auto pairs (nvim-autopairs)

Typing an opening bracket or quote also inserts its closer, and typing the closer steps over it.
`<BS>` inside an empty pair deletes both halves, and `<CR>` between brackets puts them on separate lines with the cursor indented between them.
No closer is added directly before a word. With several cursors, pairs are inserted at each one.

## Formatting (conform)

Files are formatted on save, including `init.lua`. Both the repository and installed copies use the same
[StyLua rules](../tools/nvim/posix/.stylua.toml) with two-space indentation, a 120-column target and a preference
for single quotes.

| Keys | Action |
|---|---|
| `<leader>cf` | Format buffer, or the selection in visual mode |
| `<leader>tf` | Toggle format on save |
| `gq{motion}` | Format a range through conform |

`:ConformInfo` shows which formatter runs for the current file.

## Treesitter: selections, motions and folds

| Keys | Action |
|---|---|
| `af` / `if` | Around / inside function (e.g. `daf`, `vif`) |
| `aa` / `ia` | Around / inside argument |
| `ac` / `ic` | Around / inside class |
| `]f` / `[f` | Next / previous function start |
| `]F` / `[F` | Next / previous function end |
| `<leader>a` / `<leader>A` | Swap argument with the next / previous one |
| `an` / `in` (visual) | Grow selection to the parent node / shrink to a child |
| `]n` / `[n` (visual) | Select the next / previous sibling node |
| `]N` / `[N` (visual) | Extend the selection to include the next / previous sibling |
| `al` / `il` | All lines / current line without surrounding whitespace, also after an operator |

Folds come from treesitter and start open: `zc` / `zo` / `za` close, open and toggle one, `zM` / `zR` close and open all.
Neovim lints Tree-sitter query files on entry and write. This covers the installed Datastar injection queries for HTML and templ.

## Jumping (flash)

| Keys | Action |
|---|---|
| `s` | Type a char or two, then the label shown at the target |
| `S` | Pick a treesitter node by label and select it |
| `r` (after an operator) | Act somewhere else without moving: `yr`, label, then a motion such as `iw` |
| `R` (after an operator, or visual) | Treesitter search: pick a node around any match |
| `<C-s>` (in `/` search) | Toggle jump labels on search matches |

`f` / `t` / `;` / `,` still behave like plain Vim. `cl` substitutes a character, since `s` is taken.

## Multiple cursors

Use Neovim's defaults. To change a word everywhere in the buffer, put the cursor on it and type
`zq*`, `gv`, `c`, the replacement, then `<Esc>`. Check the matches before changing them.
`<Esc>` ends Insert mode. Press `<C-l>` in Normal mode to clear the cursors. One `u` undoes the combined edit.

| Keys | Action |
|---|---|
| `Q` / `1Q` / `2Q` | Toggle / add / remove a cursor at this position |
| Visual `Q` | Place one cursor per selected line at the cursor column and enable follow mode |
| `<C-click>` | Toggle a cursor at the mouse position |
| `zq*` / `zqgn` | Place cursors at every match of the current word / last search |
| `gv` after a search placement | Select each matched range |
| `[C` / `]C` | Jump to the previous / next cursor |
| `q=` | Toggle whether relative motions move all cursors |
| `<C-l>` / `gQ` | Clear / restore the set of cursors |

Use `Q` to leave a cursor, move to the next target and repeat. Normal `Q` turns off follow mode, so you can skip a target just by moving past it.
For a case-sensitive search, try `/\Cfoo` followed by `zqgn`. See `:help multicursor` for more examples.

Bare `q` in ordinary editing windows does nothing, preventing accidental macro recording.
`q=` toggles follow mode, `q:`, `q/` and `q?` open history, and `gq` still formats text.
Buffer-local quit keys take priority, so `q` closes help, quickfix and Oil.

## Markdown (render-markdown)

Markdown buffers are rendered in place in Normal mode: heading bars, code block backgrounds, aligned tables, bullets, checkboxes, callouts and link icons.
Insert mode shows the raw text, and so does the line under the cursor, so editing is unchanged.

| Keys / command | Action |
|---|---|
| `<leader>tm` | Toggle rendering everywhere |
| `:RenderMarkdown buf_toggle` | Toggle it for this buffer only |
| `:RenderMarkdown preview` | Rendered copy in a side window while editing the raw text |

The glyphs need a Nerd Font. Code blocks show the language's icon (nvim-web-devicons) next to its name.

## Git

In a buffer tracked by git (gitsigns):

| Keys | Action |
|---|---|
| `]c` / `[c` | Next / previous hunk |
| `<leader>gs` | Stage the hunk (again to unstage); in visual, stage only the selected lines |
| `<leader>gr` | Reset the hunk, or the selected lines |
| `<leader>go` | Preview the hunk inline |
| `<leader>gD` | Diff the current file against the Git index in a new tab. Press `q` on either side to close the tab |
| `<leader>gb` | Blame the line in a popup |
| `<leader>gL` | Toggle inline blame on the current line |
| `ih` | Hunk text object (e.g. `vih`, `dih`) |

Repository views:

| Keys | Action |
|---|---|
| `<leader>gg` | Neogit status in a new tab |
| `<leader>gc` | Search commits with fzf-lua. `<C-y>` copies the hash and `<CR>` prompts to check out the commit |
| `<leader>gB` | Search branches with fzf-lua. `<CR>` switches branches |
| `<leader>gS` | Search stashes with fzf-lua. `<CR>` prompts to apply the stash |
| `<leader>gd` | Toggle Diffview of the working tree |
| `<leader>gh` | Diffview history of this file; in visual, history of the selected lines |

Inside Neogit: `s` / `u` stage and unstage, `x` discard, `c` opens the commit popup (then `c` to commit), `p` pull, `P` push, `l` log, `d` diff in Diffview, `?` lists everything, `q` closes.
Diffview prefers jj in colocated repos, and `q` closes it.

## Builds and quickfix

| Keys | Action |
|---|---|
| `<leader>cc` | Edit and run the last command. The first prompt offers `mise lint` if mise is available, otherwise `make` |
| `<leader>cr` | Repeat the command in the current working directory |
| `]e` / `[e` | Aliases for `]q` / `[q` to visit the next / previous quickfix entry |
| `:copen` / `:cclose` | Show / hide the quickfix list |

Both shortcuts run [`:make!`](https://neovim.io/doc/user/quickfix/#:make) synchronously. Editing pauses until the command finishes.
Quickfix opens for recognized errors and closes after a clean run. Use `<CR>` to jump to a location or `q` to close the list.
The shortcuts use the current buffer's compiler settings to parse output and preserve its usual `:make` command.

For Rust, run `cargo check` from a Rust file in the crate. Use `:compiler cargo` if needed and avoid forcing ANSI colours.
For long-running commands or interactive output, `:terminal` lets you continue editing without populating quickfix.

## Files and directories

`-` opens the current file's parent in Neovim's [read-only directory browser](https://neovim.io/doc/user/plugins/#dir).
`nvim .` and `:edit {directory}` use the same browser. Use `<CR>` to open, `a` / `o` to open in a vertical / horizontal split,
`-` to go up, `1-` for the global working directory, `R` to reload, and `<C-^>` to return to the previous file.
The listing has its own working directory. The project session still belongs to the global working directory.

To create a file in the listed directory, use `:edit filename` and save with `:w`.

For editable listings, run `:Oil` in a file or `:Oil {directory}` for a specific folder. Oil loads on first use.
Edit a name to rename, insert a line to create a file or remove a line to delete it. Use `:w` to review and apply changes.
Press `g?` for actions or `q` to return. Outside Oil, `-` still opens the native browser.

## Navigating splits

In Normal mode, `<A-h>`, `<A-j>`, `<A-k>` and `<A-l>` move left, down, up and right between Neovim splits.
`<C-w>p` returns to the previous split. Terminal applications keep their own keys, including `<A-h>` in fzf-lua.
Neovim keeps `<C-l>` for redraw, search highlight clearing, diff updates and cursor clearing.

## Sessions and restart

A plain `nvim` resumes the folder's tabs, windows, folds and file buffers.
Starting with file arguments, reading stdin or running headless bypasses folder sessions.
`:SessionDelete` removes the current folder's session and pauses saving until the next start.

Use `ZR` or `:restart` to reload the config while keeping the live layout. Save edits when prompted.
`:restart!` skips the snapshot and the folder restore. The bang still checks for unsaved changes.

## Built-in extras

| Keys / command | Action |
|---|---|
| `<leader>u` | `:Undotree`: browse the persistent undo history |
| `:DiffTool {left} {right}` | Diff two directories or files |
| `gc{motion}` / `gcc` | Toggle comments over a region / the current line |
| `]b` / `[b` | Next / previous buffer |
| `]q` / `[q` and `]l` / `[l` | Next / previous quickfix and location list entries |
| `:iput` | Put a register with indentation adjusted to its new context |
| `:log` | Browse Neovim logs |
| `g<` | Reopen the last messages in the pager |
| `:messages` | Message history |

## Maintenance

- `:packupdate` fetches plugin updates into a review tab. Apply with `:w` or discard with `:q`. Use `ZR` to load updated plugins.
- After removing a plugin from the config, restart and use `:packdel {name}` for that inactive plugin. This deletes its local checkout.
- Review `setup-tool diff nvim` before bringing intentional changes to the pins back with `setup-tool pull nvim`.
- `:TSUpdate` updates treesitter parsers (run automatically after nvim-treesitter updates).
- `mason-tool-installer` installs missing tools on startup. Add the package name shown by `:Mason` to `ensure_installed` to include a tool on fresh machines. Use `:MasonToolsInstall` to run the installer manually.
