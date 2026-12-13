# Hyprland and Quickshell

Keep the current appearance, shortcuts, Bluetooth pairing and address fallback.
Prefer deleting duplicated logic to introducing abstractions. The starting point
is 11,644 lines in the two Linux configuration directories, including helpers.
Check off each task after verifying it. Track desktop installation separately.

## Clipboard and mouse

- [x] Add clipboard history to the panel and keep Super+Shift+V.
- [x] Anchor clipboard history below its panel icon for both mouse and keyboard access.
- [x] Paste the selected item into the original application on Enter or click. Keep an explicit copy-only action.
- [x] Preserve available rich text and images. Use Shift+Enter for plain text.
- [x] Retain formatting across reboots and remove it with the corresponding history entry.
- [x] Pass history IDs without previews, render previews literally, and handle failures.
- [x] Identify repeated battery alerts and stop duplicates without losing useful low-battery warnings.
- [x] Replace repeated mouse subprocess calls with direct D-Bus queries.

## Reliability

- [x] Target window actions by address and cancel if the original window has gone.
- [x] Share power confirmation across the launcher, panel and logout shortcut.
- [x] Fix workspace scrolling and notification focus using Hyprland Lua dispatchers.
- [x] Disable key repeat on microphone and output mute toggles.
- [x] Fix duplicate notification dismissal, timeout units, transient cleanup and replay on reload.
- [x] Preserve Do Not Disturb and timed or indefinite Keep Awake across shell reloads.
- [x] Update Wi-Fi scanning when toggled and handle connection failures and password retries.
- [x] Render external labels as plain text.
- [x] Share media selection across the popup, bar and hardware keys. Correct playback progress.

## Simplification and performance

- [x] Organize Hyprland configuration and simplify the shortcut map using live binding descriptions.
- [x] Replace the startup sleep with window events and avoid overlapping dual displays.
- [x] Reduce duplicate popup, action and widget code while preserving the existing theme.
- [x] Consolidate periodic system, network and GPU statistics. Update the bar clock by the minute.

## Verification

- [x] Add repeatable syntax and regression checks. Compare code size with the baseline.
- [x] Check the installed Quickshell and Qt build mismatch separately from configuration errors.
- [x] Deploy approved changes and verify the active configuration and logs.
- [x] Verify clipboard format and target behavior with test data in an isolated session.

## Using the panel

Click the clipboard icon or press **Super+Shift+V** to open history below the icon.
The popup shows the first 60 matches. Type to search the full history.

| Action | Keyboard | Mouse |
| --- | --- | --- |
| Paste with available formatting | Enter | Click |
| Paste plain text | Shift+Enter | Shift+click |
| Copy without pasting | Ctrl+Enter | Right-click |
| Delete the selected entry | Ctrl+D | |

Paste targets the window that was active when the picker opened. If focus changes,
the item stays on the clipboard and no keystroke is sent. Normal applications get
Ctrl+V and known terminals get Ctrl+Shift+V. The recipient chooses which format to use.

By default, [cliphist](https://github.com/sentriz/cliphist/blob/v0.7.0/cliphist.go#L141-L158)
keeps up to 750 text and image entries on disk with no time limit. New entries
displace the oldest ones. HTML, RTF, file lists and accompanying PNGs survive
reboots alongside the main history in `$XDG_CACHE_HOME/cliphist/qs-formats`
(normally `~/.cache/cliphist/qs-formats`). The files are private to the user and
unencrypted. Clearing the clipboard cache removes the saved formats.

Ctrl+D deletes the entry and its formats together. The helper also removes
formats for missing entries on startup and after storing a new copy. This covers
duplicates, eviction and changes made directly through cliphist.

Quickshell builds the helper with a C++17 compiler, pkg-config and Qt6Gui. It
replaces both wl-paste watchers, skips password-manager hints and limits each
stored format to 5 MB. RTF needs a plain text or HTML alternative.

OpenRazer checks for low battery every ten minutes. The panel keeps one mouse
warning per level at 33%, 15% and 5%. Charging or recovering above 33% resets
the warnings. Other devices and applications keep their normal notifications.

## Repeating the checks

From the repository root, run these checks without changing the active desktop.
The Lua test covers key bindings, startup ordering, stale windows and paste focus.

```bash
lua tools/hypr/tests/check.lua
for file in tools/hypr/linux/*.lua; do luac -p "$file" || break; done
Hyprland --verify-config -c "$PWD/tools/hypr/linux/hyprland.lua"
shellcheck tools/quickshell/linux/clipboard.sh
c++ -std=c++17 -fPIC -fsyntax-only $(pkg-config --cflags Qt6Gui) tools/quickshell/linux/clipboard.cpp
wc -l tools/{hypr,quickshell}/linux/*
```

The two runtime directories now contain 10,710 lines, down 934 (8.0%).
An isolated Hyprland session verified Enter, click, plain text, copy only,
deletion, sensitive clipboard hints and a byte-for-byte PNG round trip. A fresh
Wayland session with the same cache and a new runtime directory restored the
original Unicode text, HTML and RTF byte for byte. The live
session loaded all 90 described shortcuts and matched all 37 managed files.
Quickshell 0.3.2 warns that it was built with Qt 6.12.0 while Qt 6.12.1 is
installed. Both a fresh launch and subsequent reloads passed.
