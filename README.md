# Dotfiles

Personal configuration for macOS and Windows, installed by [mise](https://mise.jdx.dev) tasks in `mise.toml`.

## Setup

```sh
mise trust && mise install   # pinned Go toolchain and linters
mise run build               # build and install setup-tool
setup-tool list pi zed       # see all files and systems for these tools
setup-tool diff              # preview missing or changed files on this system
.\setup-tool.exe diff        # same but for windows
mise run                     # install everything
```

`setup-tool list` shows every tool by default. It lists each file in a manifest folder separately, with its platform group, applicable systems and destination. The `STATUS` column compares each file with its local destination using the same rules as `diff`. It shows `synced`, `changed`, or `missing`, with `n/a` for other platforms and `error` when comparison fails. Variables such as `$HOME` and `$APPDATA` stay visible across systems.

Filter the listing with `setup-tool list --status changed,missing` or limit it to specific tools with `setup-tool list --status synced pi zed`. Use `setup-tool list --exclude-status synced,n/a` to show only changes, missing files and errors. Both flags accept repeated or comma-separated values. Exclusions take precedence.

`setup-tool diff [tool...]` prints nothing when the installed copies match the repo. Use `setup-tool pull <tool>` to bring local edits back into the repo.

## Machine-specific JSON fields

Add `ignoreFields` to an individual file in a tool manifest. For example, [Pi](tools/pi/manifest.json) keeps its installation ID on each machine.

```json
{
  "source": "posix/agent/settings.json",
  "destination": "agent/settings.json",
  "ignoreFields": ["deviceId"]
}
```

- `diff` hides these fields on both sides, even when other settings differ.
- `pull` removes them from the repo copy and leaves the local file untouched.
- `install` keeps the local values. A fresh install omits them so the app can generate its own.

Names match exact, case-sensitive top-level keys. Dots are literal. This option requires a single JSON object with unique keys. Invalid JSON stops syncing that file. Files without this option still sync byte for byte.

## Codex

[Codex settings](tools/codex/common/config.toml) include the model, desktop and terminal preferences, plugin selections, and Rust statusline. **Installing this config sets approval_policy to never and sandbox_mode to danger-full-access globally.** Review these settings before using them on another machine.

The manifest uses `"mergeTOML": true`. After rebuilding with `mise run build`, preview changes with `setup-tool diff codex`. Only keys present in the repo file are managed, including nested keys. Install preserves other local values. Pull updates existing shared keys and leaves missing ones in the repo. Add new shared keys to the repo explicitly. Arrays sync as a whole. A changed file is reserialized, so comments and formatting may be lost.

The manifest syncs only `config.toml` and expands the leading `$HOME/` in the statusline command. With Rust and Cargo available, run `mise run codex-statusline` on a fresh machine or after changing the Rust sources. It builds the provider in the repo and installs the executable in `~/.codex`. Restart Codex to load the new binary.
