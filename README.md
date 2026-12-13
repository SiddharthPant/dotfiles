# Dotfiles

Personal configuration for macOS and Windows, installed by [mise](https://mise.jdx.dev) tasks in `mise.toml`.

## Setup

```sh
mise trust && mise install   # pinned Go toolchain and linters
mise run build               # build and install setup-tool
setup-tool diff              # linux/macos preview what would change
.\setup-tool.exe diff        # same but for windows
mise run                     # install everything
```

Files are copied, not linked. Apps that edit their own settings, make copies drift: check with `setup-tool diff`, bring changes back with `setup-tool pull <tool>`.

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
