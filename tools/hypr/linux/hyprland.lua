-- Hyprland 0.57+ Lua configuration for pinaka (RTX 3090 + Acer Predator X34 GS)
-- Theme: Vanilla Adwaita (Dark / Light)

-- Monitor: Acer Predator X34 GS (3440x1440 @ 180 Hz over DP)
hl.monitor({
    output   = "",
    mode     = "3440x1440@180",
    position = "0x0",
    scale    = 1,
})

-- Autostart (session environment is exported via uwsm: ~/.config/uwsm/{env,env-hyprland})
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprctl setcursor Adwaita 24")
    hl.exec_cmd("uwsm app -- quickshell")
    hl.exec_cmd("uwsm app -- hypridle")
    hl.exec_cmd("uwsm app -- wl-paste --type text --watch cliphist store")
    hl.exec_cmd("uwsm app -- wl-paste --type image --watch cliphist store")

    -- One-shot startup layout (no sticky rules; future windows open normally):
    -- Workspace 1: Firefox (left) + Ghostty 1-tab group (right); Scratchpad: Nautilus
    hl.exec_cmd("firefox", { workspace = "1 silent", group = "barred" })
    hl.exec_cmd("sh -c 'sleep 1.5; exec ghostty'", { workspace = "1", group = "new" })
    hl.exec_cmd("nautilus", { workspace = "special:scratch silent" })
end)

-- Look, feel, VRR & input (Vanilla Adwaita)
hl.config({
    general = {
        gaps_in          = 4,
        gaps_out         = 8,
        border_size      = 2,
        col              = {
            active_border   = "rgba(3584e4cc)",
            inactive_border = "rgba(3c3c3ccc)",
        },
        resize_on_border = false,
        allow_tearing    = false,
        layout           = "scrolling",
    },

    decoration = {
        rounding = 6,
        shadow   = { enabled = false },
        blur     = { enabled = false },
    },

    animations = {
        enabled = true,
    },

    scrolling = {
        fullscreen_on_one_column = true,
        column_width             = 0.3333,
        explicit_column_widths   = "0.3333, 0.5, 0.6667, 1.0",
        focus_fit_method         = 1,
        follow_focus             = 1,
        wrap_focus               = false,
    },

    group = {
        auto_group             = true,
        insert_after_current   = false, -- append new/merged tabs to end of group
        drag_into_group        = 1,
        focus_removed_window   = true,
        col = {
            border_active          = "rgba(3584e4cc)",
            border_inactive        = "rgba(3c3c3ccc)",
            border_locked_active   = "rgba(f8e45ccc)",
            border_locked_inactive = "rgba(715e24cc)",
        },
        groupbar = {
            enabled                    = true,
            font_family                = "IBM Plex Sans",
            font_size                  = 11,
            font_weight_active         = "medium",
            font_weight_inactive       = "normal",
            height                     = 24,
            indicator_height           = 0,
            indicator_gap              = 0,
            gaps_in                    = 4,
            gaps_out                   = 4,
            gradients                  = true,
            gradient_rounding          = 5,
            keep_upper_gap             = true,
            render_titles              = true,
            scrolling                  = true,
            middle_click_close         = true,
            text_color                 = "rgb(eeeeec)",
            text_color_inactive        = "rgb(9a9996)",
            text_color_locked_active   = "rgb(f8e45c)",
            text_color_locked_inactive = "rgb(a18b4a)",
            col = {
                active          = "rgb(383838)",
                inactive        = "rgb(242424)",
                locked_active   = "rgb(383838)",
                locked_inactive = "rgb(242424)",
            },
        },
    },

    dwindle = {
        preserve_split = true,
        force_split    = 2, -- fallback if switching a workspace to dwindle
    },

    xwayland = {
        force_zero_scaling = true,
    },

    misc = {
        vrr                      = 2, -- fullscreen VRR (G-SYNC Compatible on X34 GS)
        background_color         = "rgb(1e1e1e)",
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        focus_on_activate        = true,
    },

    input = {
        kb_layout    = "us",
        follow_mouse = 1,
        sensitivity  = 0,
    },
})

hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })
hl.animation({ leaf = "global",     enabled = true, speed = 4,   bezier = "quick" })
hl.animation({ leaf = "windows",    enabled = true, speed = 3,   bezier = "quick" })
hl.animation({ leaf = "windowsIn",  enabled = false })
hl.animation({ leaf = "windowsOut", enabled = false })
hl.animation({ leaf = "fadeIn",     enabled = true, speed = 2.5, bezier = "quick" })
hl.animation({ leaf = "fadeOut",    enabled = true, speed = 2.0, bezier = "quick" })
hl.animation({ leaf = "workspaces",    enabled = false })
hl.animation({ leaf = "fadeSwitch",    enabled = false })
hl.animation({ leaf = "layers",        enabled = false })
hl.animation({ leaf = "fadeLayersIn",  enabled = false })
hl.animation({ leaf = "fadeLayersOut", enabled = false })

-- Dynamic scrolling column sizing: 1 -> full (native), 2 -> 0.5 each, 3+ -> 0.333 scrolling
local scrolling_bucket = {}
local scrolling_sync_pending = false

local function sync_scrolling_columns()
    local ws = hl.get_active_workspace()
    if not ws or ws.special or ws.tiled_layout ~= "scrolling" then
        return
    end

    local tiled = {}
    local col_xs = {}
    local active_tiled = false
    local prev_active = nil

    local function add_col_x(x)
        if not x then
            col_xs[#col_xs + 1] = false
            return
        end
        for _, cx in ipairs(col_xs) do
            if cx and math.abs(cx - x) < 10 then
                return
            end
        end
        col_xs[#col_xs + 1] = x
    end

    for _, w in ipairs(hl.get_workspace_windows(ws) or {}) do
        local is_inactive_tab = w and w.group and w.group.current and w.group.current.address ~= w.address
        if w and w.mapped and not w.hidden and not is_inactive_tab then
            if w.active then
                prev_active = w
            end
            if not w.floating then
                tiled[#tiled + 1] = w
                add_col_x(w.at and w.at.x)
                if w.active then
                    active_tiled = true
                end
            end
        end
    end

    local count = #col_xs
    local bucket = count >= 4 and 4 or count
    local key = ws.addressable_name or tostring(ws.id)
    if scrolling_bucket[key] == bucket then
        return
    end
    local prev = scrolling_bucket[key]
    scrolling_bucket[key] = bucket

    if bucket < 2 then
        return
    end

    -- 2 -> exact 50/50 edge-to-edge, 3 -> exact 33/33/33 edge-to-edge, 4+ -> 0.3333 scrolling
    local target = nil
    if bucket == 2 or bucket == 3 then
        target = "fit all"
    elseif prev ~= nil and prev ~= 3 then
        target = "colresize all 0.3333"
    end
    if not target then
        return
    end

    if not active_tiled and tiled[1] then
        hl.dispatch(hl.dsp.focus({ window = "address:" .. tiled[1].address }))
        hl.dispatch(hl.dsp.layout(target))
        if prev_active and prev_active.floating then
            hl.dispatch(hl.dsp.focus({ window = "address:" .. prev_active.address }))
        end
    else
        hl.dispatch(hl.dsp.layout(target))
    end
end

-- Defer one tick so Hyprland finishes adding/removing columns before fit/colresize runs
local function schedule_scrolling_sync()
    if scrolling_sync_pending then
        return
    end
    scrolling_sync_pending = true
    hl.timer(function()
        scrolling_sync_pending = false
        sync_scrolling_columns()
    end, { timeout = 15, type = "oneshot" })
end

hl.on("window.open", schedule_scrolling_sync)
hl.on("window.close", schedule_scrolling_sync)
hl.on("window.destroy", schedule_scrolling_sync)
hl.on("window.move_to_workspace", schedule_scrolling_sync)
hl.on("window.update_state", function(_, changes)
    if changes and changes.float ~= nil then
        schedule_scrolling_sync()
    end
end)
hl.on("workspace.active", schedule_scrolling_sync)
hl.on("config.reloaded", function()
    scrolling_bucket = {}
    schedule_scrolling_sync()
end)

-- Keybindings
local mainMod = "SUPER"

-- Core apps & Quickshell IPC
hl.bind(mainMod .. " + Return",    hl.dsp.exec_cmd("ghostty"))
hl.bind(mainMod .. " + Space",     hl.dsp.exec_cmd("qs ipc call launcher toggle"))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("qs ipc call clipboard toggle"))
hl.bind(mainMod .. " + N",         hl.dsp.exec_cmd("qs ipc call notifications toggle"))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("qs ipc call notifications toggleDnd"))
hl.bind(mainMod .. " + B",         hl.dsp.exec_cmd("firefox"))
hl.bind(mainMod .. " + E",         hl.dsp.exec_cmd("nautilus"))

-- Window management
hl.bind(mainMod .. " + Q",         hl.dsp.window.close())
hl.bind(mainMod .. " + F",         hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(mainMod .. " + V",         hl.dsp.window.float({ action = "toggle" }))
local function toggle_column_stack()
    local win = hl.get_active_window()
    if not win or win.floating or not win.workspace then return end

    local ax = win.at and win.at.x
    if not ax then return end

    local stacked, has_next, has_prev = false, false, false
    for _, w in ipairs(win.workspace:get_windows() or {}) do
        local is_inactive_tab = w.group and w.group.current and w.group.current.address ~= w.address
        if w.mapped and not w.hidden and not is_inactive_tab and not w.floating and w.address ~= win.address and w.at then
            local dx = w.at.x - ax
            if math.abs(dx) < 10 then
                stacked = true
            elseif dx > 10 then
                has_next = true
            else
                has_prev = true
            end
        end
    end

    if stacked or has_next then
        local res = hl.dispatch(hl.dsp.layout("consume_or_expel next"))
        if (not res or not res.ok) and has_prev then
            hl.dispatch(hl.dsp.layout("consume_or_expel prev"))
        end
        schedule_scrolling_sync()
    elseif has_prev then
        hl.dispatch(hl.dsp.layout("consume_or_expel prev"))
        schedule_scrolling_sync()
    end
end

hl.bind(mainMod .. " + P",         hl.dsp.window.pseudo())
hl.bind(mainMod .. " + T",         toggle_column_stack)
hl.bind(mainMod .. " + Escape",    hl.dsp.exec_cmd('flock -n "${XDG_RUNTIME_DIR:-/tmp}/quickshell-lock.lock" qs -n -p ~/.config/quickshell/LockShell.qml'))
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd("uwsm stop"))

-- Screenshots (Flameshot interactive region & instant full screen)
hl.bind("Print",         hl.dsp.exec_cmd("flameshot gui"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("flameshot full -c -p ~/Pictures/Screenshots"))

-- Focus (H/J/K/L and arrow keys)
hl.bind(mainMod .. " + H",     hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + J",     hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + K",     hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + L",     hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + Left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + Down",  hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + Up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + Right", hl.dsp.focus({ direction = "right" }))

-- Move / swap columns & windows (SUPER + SHIFT + H/J/K/L or arrow keys)
hl.bind(mainMod .. " + SHIFT + H",     hl.dsp.layout("swapcol l"))
hl.bind(mainMod .. " + SHIFT + J",     hl.dsp.window.move({ direction = "down" }))
hl.bind(mainMod .. " + SHIFT + K",     hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + L",     hl.dsp.layout("swapcol r"))
hl.bind(mainMod .. " + SHIFT + Left",  hl.dsp.layout("swapcol l"))
hl.bind(mainMod .. " + SHIFT + Down",  hl.dsp.window.move({ direction = "down" }))
hl.bind(mainMod .. " + SHIFT + Up",    hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + Right", hl.dsp.layout("swapcol r"))

-- Keyboard column/window resize (SUPER + CTRL + H/J/K/L or arrow keys)
hl.bind(mainMod .. " + CTRL + H",     hl.dsp.layout("colresize -conf"))
hl.bind(mainMod .. " + CTRL + L",     hl.dsp.layout("colresize +conf"))
hl.bind(mainMod .. " + CTRL + K",     hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + J",     hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + Left",  hl.dsp.layout("colresize -conf"))
hl.bind(mainMod .. " + CTRL + Right", hl.dsp.layout("colresize +conf"))
hl.bind(mainMod .. " + CTRL + Up",    hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + Down",  hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), { repeating = true })

-- Window groups (tabs)
local function toggle_window_group()
    hl.dispatch(hl.dsp.group.toggle())
    schedule_scrolling_sync()
end

local function group_move(dir)
    return function()
        local win = hl.get_active_window()
        if not win or win.floating then return end
        if win.group and (win.group.size or 0) > 1 then
            hl.dispatch(hl.dsp.window.move({ out_of_group = dir }))
        else
            hl.dispatch(hl.dsp.window.move({ into_or_create_group = dir }))
        end
        schedule_scrolling_sync()
    end
end

hl.bind(mainMod .. " + G",           toggle_window_group)
hl.bind(mainMod .. " + SHIFT + G",   hl.dsp.group.lock())
hl.bind(mainMod .. " + Tab",          hl.dsp.group.next())
hl.bind(mainMod .. " + SHIFT + Tab",  hl.dsp.group.prev())
hl.bind(mainMod .. " + bracketleft",  hl.dsp.group.move_window({ forward = false }))
hl.bind(mainMod .. " + bracketright", hl.dsp.group.move_window({ forward = true }))
hl.bind(mainMod .. " + ALT + H",     group_move("left"))
hl.bind(mainMod .. " + ALT + J",     group_move("down"))
hl.bind(mainMod .. " + ALT + K",     group_move("up"))
hl.bind(mainMod .. " + ALT + L",     group_move("right"))
hl.bind(mainMod .. " + ALT + Left",  group_move("left"))
hl.bind(mainMod .. " + ALT + Down",  group_move("down"))
hl.bind(mainMod .. " + ALT + Up",    group_move("up"))
hl.bind(mainMod .. " + ALT + Right", group_move("right"))

-- Scratchpad (special workspace)
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("scratch"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:scratch" }))

-- Workspaces 1-10
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Scroll through workspaces, mouse side buttons & drag/resize
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
hl.bind("mouse:275",                hl.dsp.focus({ workspace = "e-1" }))
hl.bind("mouse:276",                hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse:272",  hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273",  hl.dsp.window.resize(), { mouse = true })

-- Volume & mute (PipeWire / wpctl; Quickshell OSD reacts automatically)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })

-- Media playback (native Quickshell MPRIS IPC)
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("qs ipc call media playPause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("qs ipc call media playPause"), { locked = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("qs ipc call media next"),      { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("qs ipc call media previous"),  { locked = true })

-- Window rules
hl.window_rule({
    name           = "suppress-maximize-events",
    match          = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Plugins: hyprbars (via hyprpm) — titlebar + close button strictly on floating SSD utility windows
local hyprbars_so = "/var/cache/hyprpm/" .. (os.getenv("USER") or "sid") .. "/hyprland-plugins/hyprbars.so"
local hyprbars_file = io.open(hyprbars_so, "r")
if hyprbars_file then
    hyprbars_file:close()
    pcall(hl.plugin.load, hyprbars_so)
end

if hl.plugin and hl.plugin.hyprbars then
    hl.config({
        plugin = {
            hyprbars = {
                bar_height                 = 28,
                bar_color                  = "rgb(242424)",
                col                        = { text = "rgb(eeeeec)" },
                bar_text_font              = "IBM Plex Sans",
                bar_text_size              = 11,
                bar_text_weight            = "medium",
                bar_text_align             = "left",
                bar_buttons_alignment      = "right",
                bar_padding                = 12,
                bar_button_padding         = 8,
                bar_part_of_window         = true,
                bar_precedence_over_border = true,
            },
        },
    })

    hl.plugin.hyprbars.add_button({
        bg_color = "rgb(383838)",
        fg_color = "rgb(eeeeec)",
        size     = 18,
        icon     = "󰅖",
        action   = "hyprctl dispatch 'hl.dsp.window.close()'",
    })

    -- Hide titlebars everywhere by default; opt in only for floating utility windows below
    hl.window_rule({
        name  = "hyprbars-disable-default",
        match = { class = ".*" },
        ["hyprbars:no_bar"] = true,
    })
end

-- Floating centered TUI utilities (when launched via ghostty --class=com.pinaka.tui)
hl.window_rule({
    name   = "floating-tui",
    match  = { class = "^com\\.pinaka\\.tui$" },
    float  = true,
    center = true,
    size   = "1000 660",
    ["hyprbars:no_bar"] = false,
})

-- Firefox Picture-in-Picture
hl.window_rule({
    name  = "firefox-pip",
    match = { title = "^Picture-in-Picture$" },
    float = true,
    pin   = true,
    size  = "640 360",
})

-- Firefox dialogs, utility windows & extension popups
hl.window_rule({
    name   = "firefox-dialogs",
    match  = {
        class = "^firefox$",
        title = "negative:^(.*Mozilla Firefox( Private Browsing)?|Picture-in-Picture)$",
    },
    float  = true,
    center = true,
    ["hyprbars:no_bar"] = false,
})

hl.window_rule({
    name   = "firefox-extension-and-about",
    match  = {
        class = "^firefox$",
        title = "^(Extension:|About Mozilla Firefox).*",
    },
    float  = true,
    center = true,
    size   = "520 680",
    ["hyprbars:no_bar"] = false,
})

-- Firefox extension popups open with initialTitle "Mozilla Firefox" and rename to
-- "Extension: ..." after mapping, after static float/center rules have already run
local floated_firefox_popups = {}
hl.on("window.title", function(win)
    if not win or win.floating or win.class ~= "firefox" or floated_firefox_popups[win.address] then
        return
    end
    local t = win.title or ""
    if t:match("^Extension:") or t:match("^About Mozilla Firefox") then
        floated_firefox_popups[win.address] = true
        hl.dispatch(hl.dsp.focus({ window = "address:" .. win.address }))
        hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
        hl.dispatch(hl.dsp.window.resize({ x = 520, y = 680 }))
        hl.dispatch(hl.dsp.window.center())
        schedule_scrolling_sync()
    end
end)
hl.on("window.destroy", function(win)
    if win and win.address then
        floated_firefox_popups[win.address] = nil
    end
end)

-- Flameshot screenshot overlay, pinned captures & config dialogs
hl.window_rule({
    name  = "flameshot-float",
    match = { class = "^(org\\.flameshot\\.Flameshot|flameshot)$" },
    float = true,
})

hl.window_rule({
    name   = "flameshot-dialogs",
    match  = {
        class = "^(org\\.flameshot\\.Flameshot|flameshot)$",
        title = "^(Configuration|Information|Capture Launcher|Flameshot).*",
    },
    float  = true,
    center = true,
    ["hyprbars:no_bar"] = false,
})

hl.window_rule({
    name         = "flameshot-overlay",
    match        = { class = "^(org\\.flameshot\\.Flameshot|flameshot)$", title = "^flameshot$" },
    fullscreen   = true,
    stay_focused = true,
    no_anim      = true,
    border_size  = 0,
    rounding     = 0,
    ["hyprbars:no_bar"] = true,
})

-- Nautilus Sushi Quick Look previewer
hl.window_rule({
    name   = "floating-sushi",
    match  = { class = "^(org\\.gnome\\.NautilusPreviewer|sushi)$" },
    float  = true,
    center = true,
})

-- Calculator (Qalculate! Qt)
hl.window_rule({
    name   = "floating-calculator",
    match  = { class = "^(io\\.github\\.Qalculate\\.)?qalculate-qt$" },
    float  = true,
    center = true,
    size   = "620 460",
    ["hyprbars:no_bar"] = false,
})

-- Audio mixer (PulseAudio Volume Control)
hl.window_rule({
    name   = "floating-pavucontrol",
    match  = { class = "^(org\\.pulseaudio\\.)?pavucontrol$" },
    float  = true,
    center = true,
    size   = "900 620",
    ["hyprbars:no_bar"] = false,
})

-- System monitor (GNOME Circle Resources — GTK4/libadwaita CSD)
hl.window_rule({
    name   = "floating-resources",
    match  = { class = "^(org\\.gnome|net\\.nokyan)\\.Resources$" },
    float  = true,
    center = true,
    size   = "1280 820",
})

-- Floating CSD desktop & system utilities (GTK3/GTK4/libadwaita — native headerbars)
hl.window_rule({
    name   = "floating-csd-utilities",
    match  = {
        class = "^(io\\.github\\.kaii_lb\\.Overskride|org\\.cachyos\\.hello|org\\.gnome\\.(DiskUtility|baobab|FileRoller|Loupe|Snapshot))$",
    },
    float  = true,
    center = true,
})

-- Floating SSD system utilities & dialogs (Qt6 / GTK3 / Hyprtoolkit without headerbars — opt into hyprbars)
hl.window_rule({
    name   = "floating-ssd-utilities",
    match  = {
        class = "^(hyprland-share-picker|nm-connection-editor|nvidia-settings|btrfs-assistant|BTRFS-Assistant|(xyz\\.z3ntu\\.)?razergenie|qt6ct|cachyos-pi|(org\\.cachyos\\.)?(KernelManager|cachyos-kernel-manager|scx-manager)|qv4l2|qvidcap|cmake-gui|lstopo|zenity|yad)$",
    },
    float  = true,
    center = true,
    ["hyprbars:no_bar"] = false,
})

-- Telegram Media viewer (centered floating window instead of forced fullscreen)
hl.window_rule({
    name           = "telegram-media-viewer",
    match          = {
        class = "^org\\.telegram\\.desktop$",
        title = "^Media viewer$",
    },
    float          = true,
    center         = true,
    size           = "1280 800",
    suppress_event = "fullscreen",
})

-- Strawberry Music Player dialogs (Error, Settings, Edit Tags, About)
hl.window_rule({
    name   = "strawberry-dialogs",
    match  = {
        class         = "^org\\.strawberrymusicplayer\\.strawberry$",
        initial_title = "negative:^Strawberry Music Player$",
    },
    float  = true,
    center = true,
    ["hyprbars:no_bar"] = false,
})

-- Steam games: keep screen awake while fullscreen
hl.window_rule({
    name         = "steam-games-idle",
    match        = { class = "^steam_app_.*$" },
    idle_inhibit = "fullscreen",
})

-- Steam utility popups
hl.window_rule({
    name   = "steam-popups",
    match  = { class = "^steam$", title = "^(Friends List|Steam Settings|Special Offers)$" },
    float  = true,
    center = true,
})
