-- Hyprland 0.57+ Lua configuration for pinaka (RTX 3090 + Acer Predator X34 GS)
-- Theme: Matte Black / Minimal Monochrome

-- Monitor: Acer Predator X34 GS (3440x1440 @ 180 Hz over DP)
hl.monitor({
    output   = "",
    mode     = "3440x1440@180",
    position = "0x0",
    scale    = 1,
})

-- Environment variables (NVIDIA + Wayland + Cursor)
hl.env("XCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE", "20")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("HYPRCURSOR_SIZE", "20")
hl.env("GBM_BACKEND", "nvidia-drm")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
hl.env("LIBVA_DRIVER_NAME", "nvidia")
hl.env("NVD_BACKEND", "direct")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QML_DISABLE_DISTANCEFIELD", "1")
hl.env("FREETYPE_PROPERTIES", "autofitter:no-stem-darkening=0 autofitter:darkening-parameters=500,400,1000,275,1667,275,2333,0")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-- Autostart
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP QT_QPA_PLATFORM QT_QPA_PLATFORMTHEME QML_DISABLE_DISTANCEFIELD FREETYPE_PROPERTIES")
    hl.exec_cmd("hyprctl setcursor Bibata-Modern-Classic 20")
    hl.exec_cmd("quickshell")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
end)

-- Look, feel, VRR & input (Matte Black / Minimal Monochrome)
hl.config({
    general = {
        gaps_in          = 4,
        gaps_out         = 8,
        border_size      = 2,
        col              = {
            active_border   = "rgba(e4e4e7cc)",
            inactive_border = "rgba(27272acc)",
        },
        resize_on_border = false,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding = 6,
        shadow   = { enabled = false },
        blur     = { enabled = false },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
        force_split    = 2, -- always open new windows on the right / bottom
    },

    xwayland = {
        force_zero_scaling = true,
    },

    misc = {
        vrr                      = 2, -- fullscreen VRR (G-SYNC Compatible on X34 GS)
        background_color         = "rgb(0b0b0c)",
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        focus_on_activate        = true,
    },

    input = {
        kb_layout    = "us",
        kb_options   = "ctrl:nocaps",
        follow_mouse = 1,
        sensitivity  = 0,
    },
})

hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })
hl.animation({ leaf = "global",     enabled = true, speed = 4,   bezier = "quick" })
hl.animation({ leaf = "windows",    enabled = true, speed = 3,   bezier = "quick" })
hl.animation({ leaf = "workspaces", enabled = false })

-- Keybindings
local mainMod = "SUPER"

-- Core apps & Quickshell IPC
hl.bind(mainMod .. " + Return",    hl.dsp.exec_cmd("ghostty"))
hl.bind(mainMod .. " + Space",     hl.dsp.exec_cmd("qs ipc call launcher toggle"))
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("qs ipc call clipboard toggle"))
hl.bind(mainMod .. " + N",         hl.dsp.exec_cmd("qs ipc call notifications toggle"))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("qs ipc call notifications toggleDnd"))
hl.bind(mainMod .. " + B",         hl.dsp.exec_cmd("firefox-bin"))
hl.bind(mainMod .. " + E",         hl.dsp.exec_cmd("nautilus"))

-- Window management
hl.bind(mainMod .. " + Q",         hl.dsp.window.close())
hl.bind(mainMod .. " + F",         hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(mainMod .. " + V",         hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + P",         hl.dsp.window.pseudo())
hl.bind(mainMod .. " + T",         hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + Escape",    hl.dsp.exec_cmd('flock -n "${XDG_RUNTIME_DIR:-/tmp}/quickshell-lock.lock" qs -n -p ~/.config/quickshell/LockShell.qml'))
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exit())

-- Screenshots (Flameshot interactive region & instant full screen)
hl.bind("Print",         hl.dsp.exec_cmd("flameshot gui"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("flameshot full -c -p ~/Pictures/Screenshots"))

-- Vim-style focus (H/J/K/L)
hl.bind(mainMod .. " + H", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + J", hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + K", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + L", hl.dsp.focus({ direction = "right" }))

-- Move windows (SUPER + SHIFT + H/J/K/L)
hl.bind(mainMod .. " + SHIFT + H", hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + J", hl.dsp.window.move({ direction = "down" }))
hl.bind(mainMod .. " + SHIFT + K", hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.window.move({ direction = "right" }))

-- Keyboard resize (SUPER + CTRL + H/J/K/L)
hl.bind(mainMod .. " + CTRL + H", hl.dsp.window.resize({ x = -40, y = 0,   relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + L", hl.dsp.window.resize({ x = 40,  y = 0,   relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + K", hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + J", hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), { repeating = true })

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
                bar_color                  = "rgb(141416)",
                col                        = { text = "rgb(ececef)" },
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
        bg_color = "rgb(28282e)",
        fg_color = "rgb(ececef)",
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

-- Floating centered TUI utilities (wiremix, bluetui, nmtui, btop, nvtop)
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
    ["hyprbars:no_bar"] = false,
})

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
    name        = "flameshot-overlay",
    match       = { class = "^(org\\.flameshot\\.Flameshot|flameshot)$", title = "^flameshot$" },
    float       = true,
    move        = "0 0",
    pin         = true,
    no_anim     = true,
    border_size = 0,
    ["hyprbars:no_bar"] = true,
})

-- Nautilus Sushi Quick Look previewer
hl.window_rule({
    name   = "floating-sushi",
    match  = { class = "^(org\\.gnome\\.NautilusPreviewer|sushi)$" },
    float  = true,
    center = true,
})

-- Image viewer & screenshot annotator
hl.window_rule({
    name   = "floating-media-tools",
    match  = { class = "^(imv|com\\.gabm\\.satty)$" },
    float  = true,
    center = true,
    ["hyprbars:no_bar"] = false,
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

-- Standalone Qt6 utility dialogs (RazerGenie, Qt6 Settings)
hl.window_rule({
    name   = "floating-qt-utilities",
    match  = { class = "^((xyz\\.z3ntu\\.)?razergenie|qt6ct)$" },
    float  = true,
    center = true,
    ["hyprbars:no_bar"] = false,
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
