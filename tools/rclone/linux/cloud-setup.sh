#!/usr/bin/env bash
set -euo pipefail
umask 077

mkdir -p "$HOME/Cloud"
remotes=$(rclone listremotes)
indexed=$(rclone listremotes --type '{drive,onedrive}' --exact)
units=()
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
	# Only backends with change notifications can keep long-lived listings fresh.
	dropin="$HOME/.config/systemd/user/rclone@$name.service.d/10-index.conf"
	target=../rclone-index.conf
	if grep -Fxq "$name:" <<<"$indexed"; then
		mkdir -p "$(dirname "$dropin")"
		if [[ $(readlink "$dropin" || true) != "$target" ]]; then
			ln -s "$target" "$dropin"
		fi
	elif [[ $(readlink "$dropin" || true) == "$target" ]]; then
		unlink "$dropin"
	fi
	units+=("rclone@$name.service")
done

systemctl --user daemon-reload
if ((${#units[@]})); then
	systemctl --user enable --now --no-block "${units[@]}"
fi

if grep -Fxq 'iCloudDrive:' <<<"$remotes"; then
	stamp="$HOME/.local/state/rclone/icloud-login"
	mkdir -p "$(dirname "$stamp")"
	if [[ ! -e $stamp ]]; then touch "$stamp"; fi
	systemctl --user enable --now icloud-reminder.timer ardia-sleep.service
fi
