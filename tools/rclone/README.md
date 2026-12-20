# Cloud folders in Files

On CachyOS, install rclone, fuse3, Ghostty and libnotify. Deploy this tool with
`setup-tool install rclone`. Run `rclone config` locally and add the
accounts you use, one at a time. Use these exact remote names.

| Remote | Storage type | Sign-in |
| --- | --- | --- |
| GoogleDrive | [drive](https://rclone.org/drive/) | Browser, full Drive access for editing |
| OneDrive | [onedrive](https://rclone.org/onedrive/) | Browser, confirm the intended drive |
| iCloudDrive | [iclouddrive](https://rclone.org/iclouddrive/) | Drive, regular Apple password and 2FA |

The iCloudDrive remote also mounts iCloud Photos read-only with a separate cache.
Select only drive during setup.

Keep the private rclone configuration outside Git. It contains access tokens
and a reversibly obscured Apple password. Protect the VFS cache too.

Run `bash ~/.local/bin/rclone-cloud-setup.sh` after adding accounts. It enables
login mounts under `~/Cloud`. Files displays the mounts automatically.
For additional accounts, pass their configured remote names as arguments,
for example `bash ~/.local/bin/rclone-cloud-setup.sh WorkDrive`. Use letters,
digits and underscores. For a separate work login, select **No** at
the automatic browser prompt in `rclone config`. In a second terminal run
the displayed [authorization command](https://rclone.org/remote_setup/)
with `--auth-no-open-browser` appended. Open the printed local link only
in the work container. Paste the result at `config_token>` in the first
terminal. Treat the returned token as a secret.

Check readiness with `findmnt -t fuse.rclone`. Opening each
folder verifies that its provider responds.

Each mount uses the [full VFS cache](https://rclone.org/commands/rclone_mount/)
with a 10 GiB target and 24-hour maximum idle age. Open or pending files can
exceed the target. Allow uploads to finish before logging out. Changes and
deletions affect the cloud account. This cache is not an offline backup.

## Renew Apple access

Allow uploads to finish. Click **Reauthenticate** in the Quickshell reminder
or launch **Reauthenticate iCloud** from the application launcher. Complete
Apple verification in Ghostty. The helper restarts both iCloud mounts and
resets the reminder after success.

The user timer checks at startup and daily at 10 AM local time. It starts
reminding after 28 days, based on the first setup or last successful shortcut
run. This estimates the usual 30-day trust period. If Apple expires the
session earlier, use the launcher directly. The timer stores only a timestamp
in `~/.local/state/rclone/icloud-login`.

## Google Drive

For recurring Google quota errors, see
[creating a personal OAuth client](https://rclone.org/drive/#making-your-own-client-id).
