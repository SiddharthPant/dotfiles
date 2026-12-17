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

`setup-tool list` shows every tool by default. It lists each file in a manifest folder separately, with its platform group, applicable systems and destination. Variables such as `$HOME` and `$APPDATA` stay visible across systems.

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

The statusline command uses a leading `$HOME/`, expanded by setup-tool. The manifest copies Rust sources. To build the executable on a fresh machine, run `cargo build --release --locked --manifest-path tools/codex/common/statusline/Cargo.toml` from the repo root and copy `tools/codex/common/statusline/target/release/sid-statusline` to `~/.codex/sid-statusline` (append `.exe` to both on Windows). Restart Codex after replacing the binary.
