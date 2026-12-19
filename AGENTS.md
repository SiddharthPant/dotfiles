This repo holds personal dotfiles for macOS and Windows.
`setup-tool` (Go, `setup-tool/`) copies each tool's files from `tools/<name>/` into the home folder, as listed in the manifests.
The repo is driven by mise; see `mise.toml` for the tasks and pinned tools.
Let the code do the talking: skip comments that restate a line, and prefer doc comments that explain why.
Get approval before running destructive commands, such as `setup-tool install`, `setup-tool pull`, or `mise run install`.
Do not create git commits unless explicitly asked. Commit messages are a single-line subject with no co-author trailers.

**Quickshell restarts on Hyprland with UWSM:** Check `qs list --all` and stop only the main shell with `qs kill --pid <PID>` if it is running. Leave lock screens, other instances and whole scopes alone. Start `uwsm app -t service -p KillMode=process -- quickshell -n` so the user service owns the shell independently of the agent and restarting it leaves launched apps running. Avoid the default scope, foreground launches and shell backgrounding. After the launch command exits, run `qs list` and `qs ipc show` in a separate tool call to verify the main shell survived and responds.
