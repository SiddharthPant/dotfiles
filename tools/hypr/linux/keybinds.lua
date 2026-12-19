-- The shortcuts popup reads these descriptions from hyprctl binds.
local function bind(category, keys, label, dispatcher, flags)
    flags = flags or {}
    flags.description = category .. " | " .. label
    hl.bind(keys, dispatcher, flags)
end

local super = "SUPER + "
local exec = hl.dsp.exec_cmd
local window = hl.dsp.window
local group = hl.dsp.group

bind("Apps & Shell", super .. "Return", "Open Terminal (Ghostty)", exec("ghostty"))
bind("Apps & Shell", super .. "Space", "Toggle App Launcher", exec("qs ipc call launcher toggle"))
bind("Apps & Shell", super .. "SHIFT + V", "Open Clipboard History", exec("qs ipc call clipboard toggle"))
bind("Apps & Shell", super .. "N", "Notifications & Calendar", exec("qs ipc call notifications toggle"))
bind("Apps & Shell", super .. "SHIFT + N", "Toggle Do Not Disturb", exec("qs ipc call notifications toggleDnd"))
bind("Apps & Shell", super .. "B", "Open Browser (Ardia)", exec("/usr/bin/ardia"))
bind("Apps & Shell", super .. "E", "Open File Manager (Nautilus)", exec("nautilus"))

bind("Window", super .. "Q", "Close Active Window", window.close())
bind("Window", super .. "F", "Toggle Fullscreen", window.fullscreen({ mode = "fullscreen", action = "toggle" }))
bind("Window", super .. "V", "Toggle Floating Window", window.float({ action = "toggle" }))
bind("Window", super .. "P", "Toggle Pseudotile", window.pseudo())
bind("Window", super .. "T", "Toggle Split Direction", hl.dsp.layout("togglesplit"))
bind("Window", super .. "Escape", "Lock Screen", exec('flock -n "${XDG_RUNTIME_DIR:-/tmp}/quickshell-lock.lock" qs -n -p ~/.config/quickshell/LockShell.qml'))
bind("Window", super .. "SHIFT + E", "Confirm Logout", exec("qs ipc call power confirmLogout"))

bind("Screenshots", "Print", "Screenshot (Interactive Region)", exec("flameshot gui"))
bind("Screenshots", "SHIFT + Print", "Screenshot (Full Screen to Clipboard & File)", exec("flameshot full -c -p ~/Pictures/Screenshots"))

for _, spec in ipairs({
    { "H", "Left",  -40,   0, "Narrower" },
    { "J", "Down",    0,  40, "Taller" },
    { "K", "Up",      0, -40, "Shorter" },
    { "L", "Right",  40,   0, "Wider" },
}) do
    local key, arrow, dx, dy, size = table.unpack(spec)
    local dir = arrow:lower()
    for _, k in ipairs({ key, arrow }) do
        bind("Focus & Layout", super .. k, "Focus Window " .. arrow, hl.dsp.focus({ direction = dir }))
        bind("Focus & Layout", super .. "SHIFT + " .. k, "Move Window " .. arrow, window.move({ direction = dir }))
        bind("Focus & Layout", super .. "CTRL + " .. k, "Resize Window " .. size .. " (40px)",
             window.resize({ x = dx, y = dy, relative = true }), { repeating = true })
        bind("Tabs & Groups", super .. "ALT + " .. k, "Merge Into / Pull Out of Group (" .. arrow .. ")", function()
            local win = hl.get_active_window()
            if not win or win.floating then return end
            local grouped = win.group and win.group.size > 1
            hl.dispatch(window.move(grouped and { out_of_group = dir } or { into_or_create_group = dir }))
        end)
    end
end

bind("Tabs & Groups", super .. "G", "Toggle Tabbed Group", group.toggle())
bind("Tabs & Groups", super .. "SHIFT + G", "Lock / Unlock Tabbed Group", group.lock())
bind("Tabs & Groups", super .. "Tab", "Next Tab in Group", group.next())
bind("Tabs & Groups", super .. "SHIFT + Tab", "Previous Tab in Group", group.prev())
bind("Tabs & Groups", super .. "bracketleft", "Move Tab Left in Group", group.move_window({ forward = false }))
bind("Tabs & Groups", super .. "bracketright", "Move Tab Right in Group", group.move_window({ forward = true }))

local function numberedWorkspaces()
    local list = {}
    for _, ws in ipairs(hl.get_workspaces()) do
        if ws.id and ws.id > 0 then table.insert(list, ws) end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

local function changeId(ws, id)
    if ws.id ~= id then
        hl.dispatch(hl.dsp.workspace.change_id({ workspace = ws, id = id }))
    end
end

local function compactWorkspaces()
    for id, ws in ipairs(numberedWorkspaces()) do
        changeId(ws, id)
    end
end

-- Wait until Hyprland has released the removed workspace's ID.
hl.on("workspace.removed", function()
    hl.timer(compactWorkspaces, { timeout = 20, type = "oneshot" })
end)

local function moveWorkspace(target, step)
    local active = hl.get_active_workspace()
    if not active or not active.id or hl.get_active_special_workspace() then return end

    local list = numberedWorkspaces()
    local source = active.id
    if step then
        for i, ws in ipairs(list) do
            if ws.id == source and list[i + step] then
                target = list[i + step].id
                break
            end
        end
    end
    if not target or target == source then return end

    local other = hl.get_workspace(target)
    if other then
        -- Occupied IDs cannot be assigned directly. Park the destination above the last ID.
        changeId(other, list[#list].id + 1)
    end
    changeId(active, target)
    if other then changeId(other, source) end
end

bind("Workspaces", super .. "ALT + bracketleft", "Move Workspace Left", function() moveWorkspace(nil, -1) end)
bind("Workspaces", super .. "ALT + bracketright", "Move Workspace Right", function() moveWorkspace(nil, 1) end)
bind("Workspaces", super .. "S", "Toggle Scratchpad", hl.dsp.workspace.toggle_special("scratch"))
bind("Workspaces", super .. "SHIFT + S", "Send Window to Scratchpad", window.move({ workspace = "special:scratch" }))
for i = 1, 10 do
    local key = i % 10
    bind("Workspaces", super .. key, "Switch to Workspace " .. i, hl.dsp.focus({ workspace = i }))
    bind("Workspaces", super .. "SHIFT + " .. key, "Move Window to Workspace " .. i, window.move({ workspace = i }))
    bind("Workspaces", super .. "ALT + " .. key, "Move Workspace to " .. i, function() moveWorkspace(i) end)
end

bind("Mouse", super .. "mouse_down", "Next Workspace", hl.dsp.focus({ workspace = "e+1" }))
bind("Mouse", super .. "mouse_up", "Previous Workspace", hl.dsp.focus({ workspace = "e-1" }))
bind("Mouse", "mouse:275", "Previous Workspace", hl.dsp.focus({ workspace = "e-1" }))
bind("Mouse", "mouse:276", "Next Workspace", hl.dsp.focus({ workspace = "e+1" }))
bind("Mouse", super .. "mouse:272", "Drag Window", window.drag(), { mouse = true })
bind("Mouse", super .. "mouse:273", "Resize Window", window.resize(), { mouse = true })

local function audio(key, label, command, repeatable)
    bind("Audio & Media", "XF86Audio" .. key, label, exec(command), { locked = true, repeating = repeatable })
end
audio("RaiseVolume", "Volume Up (+5%)", "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+", true)
audio("LowerVolume", "Volume Down (-5%)", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-", true)
audio("Mute", "Mute / Unmute Output Audio", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
audio("MicMute", "Mute / Unmute Microphone", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle")
audio("Play", "Media Play / Pause", "qs ipc call media playPause")
audio("Pause", "Media Play / Pause", "qs ipc call media playPause")
audio("Next", "Media Next Track", "qs ipc call media next")
audio("Prev", "Media Previous Track", "qs ipc call media previous")
