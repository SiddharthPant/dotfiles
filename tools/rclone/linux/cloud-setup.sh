#!/usr/bin/env bash
set -euo pipefail
umask 077

systemctl --user daemon-reload
mkdir -p "$HOME/Cloud"
remotes=$(rclone listremotes)
for name in GoogleDrive OneDrive iCloudDrive iCloudPhotos "$@"; do
	[[ $name =~ ^[A-Za-z0-9_]+$ ]] || {
		echo "Invalid remote name" >&2; exit 1
	}
	remote=$name
	if [[ $name == iCloudPhotos ]]; then remote=iCloudDrive; fi
	if ! grep -Fxq "$remote:" <<<"$remotes"; then
		echo "Skipping unconfigured $name"
		continue
	fi
	path="$HOME/Cloud/$name"
	# A disconnected drive should reject writes instead of silently saving locally.
	if [[ ! -e $path ]]; then
		mkdir -m 500 "$path"
	fi
	systemctl --user enable --now --no-block "rclone@$name.service"
done

if grep -Fxq 'iCloudDrive:' <<<"$remotes"; then
	stamp="$HOME/.local/state/rclone/icloud-login"
	mkdir -p "$(dirname "$stamp")"
	if [[ ! -e $stamp ]]; then touch "$stamp"; fi
	systemctl --user enable --now icloud-reminder.timer
fi
