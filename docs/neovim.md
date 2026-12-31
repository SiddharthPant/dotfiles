# Neovim guide

Requires Neovim 0.13 or newer. Leader is `<Space>`.
Press `<Space>` and wait, and which-key lists everything under it.

The [config](../tools/nvim/posix/init.lua) deploys to `~/.config/nvim` with `setup-tool install nvim`, along with the Tree-sitter injection queries.
`vim.pack` manages `nvim-pack-lock.json` locally on each machine rather than syncing it through dotfiles.

## Finding (command mode & quickfix)

Files, buffers, help tags and recent files open directly in command mode with Neovim's fuzzy popup wildmenu.
Grep populates the quickfix list.

| Keys | Action |
|---|---|
| `<leader><Space>` | `:find ` — fuzzy-find project files via `fd`/`rg` (`findfunc`) |
| `<leader><BS>` | `:buffer ` — switch open buffers |
| `<leader>/` | `:grep! ` — ripgrep across the project into quickfix |
| `<leader>?` | Grep the word under the cursor, or the selection in visual mode |
| `<leader>fh` | `:help ` — help tags |
| `<leader>fo` | `:Oldfiles ` — recent files |

## Command-line completion

Insert mode has no autocomplete. Command mode (`:`, `/`, `?`) uses Neovim's native fuzzy popup wildmenu, opened automatically as you type via `wildtrigger()`.

## Treesitter: selections and folds

| Keys | Action |
|---|---|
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

## Git

In a buffer tracked by git (gitsigns):

| Keys | Action |
|---|---|
| `]c` / `[c` | Next / previous hunk |
| `<leader>gs` | Stage the hunk (again to unstage); in visual, stage only the selected lines |
| `<leader>gr` | Reset the hunk, or the selected lines |
| `<leader>go` | Preview the hunk inline |
| `<leader>gD` | Diff the current file against the Git index in a new tab |
| `<leader>gb` | Blame the line in a popup |
| `<leader>gL` | Toggle inline blame on the current line |
| `ih` | Hunk text object (e.g. `vih`, `dih`) |

Repository views:

| Keys | Action |
|---|---|
| `<leader>gg` | Neogit status in a new tab |
| `<leader>gd` | Toggle Diffview of the working tree |
| `<leader>gh` | Diffview history of this file; in visual, history of the selected lines |

Inside Neogit: `s` / `u` stage and unstage, `x` discard, `c` opens the commit popup (then `c` to commit), `p` pull, `P` push, `l` log, `d` diff in Diffview, `?` lists everything, `q` closes.
Diffview prefers jj in colocated repos, and `q` closes it.

## Builds and quickfix

| Keys | Action |
|---|---|
| `<leader>cc` | Edit and run the last command. The first prompt offers `mise lint` if mise is available, otherwise `make` |
| `<leader>cr` | Repeat the command in the current working directory |
| `]q` / `[q` | Visit the next / previous quickfix entry |
| `:copen` / `:cclose` | Show / hide the quickfix list |

Both shortcuts run [`:make!`](https://neovim.io/doc/user/quickfix/#:make) synchronously. Editing pauses until the command finishes.
Quickfix opens for recognized errors and closes after a clean run. Use `<CR>` to jump to a location or `q` to close the list.
The shortcuts use the current buffer's compiler settings to parse output and preserve its usual `:make` command.

For Rust, run `cargo check` from a Rust file in the crate. Use `:compiler cargo` if needed and avoid forcing ANSI colours.
For long-running commands or interactive output, `:terminal` lets you continue editing without populating quickfix.

## Files and directories

`-` opens the current file's parent directory in `mini.files` (and goes up a level when already inside it). `<leader>e` toggles the explorer at the working directory.
Edit names directly to rename, insert lines to create files or directories (trailing `/`), or delete lines to remove entries, then press `=` to synchronize changes.

`nvim .` and `:edit {directory}` still use Neovim's built-in [read-only directory browser](https://neovim.io/doc/user/plugins/#dir).

## Splits and windows

In Normal mode, `<A-h>`, `<A-j>`, `<A-k>` and `<A-l>` move left, down, up and right between Neovim splits.
`<C-w>p` returns to the previous split, and `<leader>tw` toggles splits between side-by-side and stacked layouts.
Terminal applications keep their own keys.
Neovim keeps `<C-l>` for redraw, search highlight clearing, diff updates and cursor clearing.

| Keys | Action |
|---|---|
| `<C-w>s` / `<C-w>v` | Open a horizontal / vertical split |
| `<C-w>H` / `J` / `K` / `L` | Move the current window to the far left / bottom / top / right (full height or width) |
| `<C-w>r` / `<C-w>R` | Rotate windows forward / backward within the same split group |
| `<C-w>x` | Swap the current window with the next window in the same split group |
| `<C-w>=` | Equalize all window sizes |
| `<C-w>_` / `<C-w>\|` | Maximize window height / width (or set an exact size with a count, e.g. `100<C-w>\|`) |
| `<C-w>+` / `<C-w>-` | Increase / decrease height (takes a count, e.g. `10<C-w>+`) |
| `<C-w>>` / `<C-w><` | Increase / decrease width (takes a count, e.g. `20<C-w>>`) |
| `<C-w>T` | Move the current window to its own tab (temporary zoom; `<C-w>c` closes it) |
| `<C-w>c` / `<C-w>o` | Close the current window / close all other windows (`:only`) |

For a master-stack layout (one wide window on the left and two stacked on the right): from one window, press `<C-w>v`, `<C-w>s`, then `<A-h>` and `20<C-w>>`. From three existing splits, stack them with `<leader>tw` if needed, focus the master window and press `<C-w>H`.

## Restart

Use `ZR` or `:restart` to reload the config while keeping the live layout. Save edits when prompted.
`:restart!` skips the snapshot. The bang still checks for unsaved changes.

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
- After removing plugins from the config, restart and use `:packdel ++all` (or `:packdel {name}`) to delete inactive local checkouts and drop them from the local lockfile.
- `:TSUpdate` updates treesitter parsers (run automatically after nvim-treesitter updates).
