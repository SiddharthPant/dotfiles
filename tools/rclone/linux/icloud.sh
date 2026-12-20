#!/usr/bin/env bash
set -euo pipefail
umask 077
stamp="$HOME/.local/state/rclone/icloud-login"

case ${1:-} in
remind)
	[[ -f $stamp ]] || exit 0
	age=$((($(date +%s) - $(stat -c %Y "$stamp")) / 86400))
	((age >= 28)) || exit 0
	grep -Fxq 'iCloudDrive:' <<<"$(rclone listremotes)" || exit 0
	action=$(notify-send -a iCloud -i network-server -t 0 -A default=Reauthenticate \
		"Renew iCloud sign-in" "Signed in $age days ago. Apple trust usually lasts 30 days. Renew Drive and Photos.")
	if [[ $action == default ]]; then
		systemctl --user start --no-block icloud-reauth.service
	fi
	;;
reconnect)
	trap 'code=$?; if ((code)); then read -rp "Renewal or remount failed. Press Enter to close." || true; fi' EXIT
	echo "Finish any iCloud uploads before completing Apple verification. Both mounts will restart."
	rclone config reconnect iCloudDrive:
	systemctl --user restart rclone@iCloudDrive.service rclone@iCloudPhotos.service
	mkdir -p "$(dirname "$stamp")"
	touch "$stamp"
	systemctl --user stop icloud-reminder.service
	notify-send -a iCloud "iCloud sign-in renewed" "Drive and Photos have restarted."
	;;
*) exit 2 ;;
esac
