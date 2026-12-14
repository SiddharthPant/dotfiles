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
        layout           = "dwindle",
    },

    dwindle = {
        force_split    = 2, -- New tiles go right or below, regardless of cursor position.
        preserve_split = true,
    },

    decoration = {
        rounding = 6,
        shadow   = { enabled = false },
        blur     = { enabled = false },
    },

    animations = {
        enabled = true,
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
        kb_layout          = "us",
        numlock_by_default = true,
        follow_mouse       = 1,
        sensitivity        = 0,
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
