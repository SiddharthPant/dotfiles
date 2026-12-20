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

## Directory listings

The setup script links a systemd drop-in for Google Drive and OneDrive mounts.
It warms the directory tree in memory at startup, keeps listings for 24 hours
and polls for changes every minute. OneDrive uses [delta listings](https://rclone.org/onedrive/#onedrive-delta)
to avoid walking into locked folders individually. Indexing costs API requests
and RAM. File contents remain on demand, including reads by thumbnailers.
Apple mounts retain the default five-minute directory cache.

When upgrading an existing installation, rerun the setup script with any
extra remote names. Finish uploads and close Files tabs on those drives
before restarting the affected services or logging out.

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

Use a separate Google Cloud project and [Desktop OAuth client](https://rclone.org/drive/#making-your-own-client-id)
per account to isolate project quotas. Enable the Drive API in each project.
[Personal mode](https://support.google.com/cloud/answer/15544987) restricts each
client to its creator. Keep the downloaded JSON outside Git. Enter the matching
client ID and secret in `rclone config` and obtain a fresh token in the matching
browser container. Keep any encoded authorization argument out of shell history.
When migrating an existing mount, keep its remote name, verify access with
`rclone lsf` and restart only that mount after pending uploads finish.
