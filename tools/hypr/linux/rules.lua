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
local hyprbars_so = "/var/cache/hyprpm/" .. (os.getenv("USER") or "") .. "/hyprland-plugins/hyprbars.so"
local hyprbars_file = io.open(hyprbars_so, "r")
if hyprbars_file then
    hyprbars_file:close()
    pcall(hl.plugin.load, hyprbars_so)
end

local bars = hl.plugin and hl.plugin.hyprbars
if bars then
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

    bars.add_button({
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

-- Only server-decorated utilities need a titlebar. The plugin may be
-- absent after an upgrade or during offline configuration validation.
local function utility(name, match, options)
    local rule = options or {}
    rule.name, rule.match = name, match
    rule.float, rule.center = true, true
    if bars and rule.titlebar then rule["hyprbars:no_bar"] = false end
    rule.titlebar = nil
    hl.window_rule(rule)
end

utility("floating-tui", { class = [[^com\.pinaka\.tui$]] }, { titlebar = true, size = "1000 660" })

utility("ardia-utilities", { class = "^ardia-(settings|import|little)$" })

hl.window_rule({
    name = "ardia-pip", match = { class = "^ardia-pip-.*$" },
    float = true, pin = true, keep_aspect_ratio = true, no_initial_focus = true,
    size = { "monitor_h / 3", "monitor_h * 3 / 16" },
    move = { "monitor_w - window_w - 16", "monitor_h - window_h - 16" },
})

-- Ardia uses Chromium app IDs for extension windows. Other web apps can
-- have the same class format, so match only known extension IDs.
local extension_ids = {
    "nngceckbapebfimnlniiiahkandclblb", -- Bitwarden
    "blockjmkbacgjkknlgpkjjiijinjdanf", -- uBlock Origin
    "chphlpgkkbolifaimnlloiipkdnihall", -- OneTab
    "khncfooichmfjbepaaaebmommgaepoid", -- Unhook
    "mnjggcdmjocbbbhaepdhchncahnbgone", -- SponsorBlock
    "gppongmhjkpfnbhagpmjfkannfbllamg", -- Wappalyzer
}
utility("ardia-extension-windows", {
    initial_class = "^chrome-(" .. table.concat(extension_ids, "|") .. ")-Default$",
}, { titlebar = true, size = "520 680" })

hl.window_rule({
    name = "firefox-pip", match = { title = "^Picture-in-Picture$" },
    float = true, pin = true, size = "640 360",
})
utility("firefox-dialogs", {
    class = "^firefox$", title = "negative:^(.*Mozilla Firefox( Private Browsing)?|Picture-in-Picture)$",
}, { titlebar = true })
utility("firefox-extension-and-about", {
    class = "^firefox$", title = "^(Extension:|About Mozilla Firefox).*",
}, { titlebar = true, size = "520 680" })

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
        hl.dispatch(hl.dsp.focus({ window = win }))
        hl.dispatch(hl.dsp.window.float({ window = win, action = "toggle" }))
        hl.dispatch(hl.dsp.window.resize({ window = win, x = 520, y = 680 }))
        hl.dispatch(hl.dsp.window.center({ window = win }))
    end
end)
hl.on("window.destroy", function(win)
    if win and win.address then
        floated_firefox_popups[win.address] = nil
    end
end)

local flameshot = [[^(org\.flameshot\.Flameshot|flameshot)$]]
hl.window_rule({ name = "flameshot-float", match = { class = flameshot }, float = true })
utility("flameshot-dialogs", {
    class = flameshot, title = "^(Configuration|Information|Capture Launcher|Flameshot).*",
}, { titlebar = true })
hl.window_rule({
    name = "flameshot-overlay", match = { class = flameshot, title = "^flameshot$" },
    fullscreen = true, stay_focused = true, no_anim = true, border_size = 0, rounding = 0,
    ["hyprbars:no_bar"] = bars and true or nil,
})

utility("floating-sushi", { class = [[^(org\.gnome\.NautilusPreviewer|sushi)$]] })
utility("floating-calculator", { class = [[^(io\.github\.Qalculate\.)?qalculate-qt$]] },
        { titlebar = true, size = "620 460" })
utility("floating-pavucontrol", { class = [[^(org\.pulseaudio\.)?pavucontrol$]] },
        { titlebar = true, size = "900 620" })
utility("floating-resources", { class = [[^(org\.gnome|net\.nokyan)\.Resources$]] }, { size = "1280 820" })
utility("floating-csd-utilities", {
    class = [[^(io\.github\.kaii_lb\.Overskride|org\.cachyos\.hello|org\.gnome\.(DiskUtility|baobab|FileRoller|Loupe|Snapshot))$]],
})
utility("floating-ssd-utilities", {
    class = [[^(hyprland-share-picker|nm-connection-editor|nvidia-settings|btrfs-assistant|BTRFS-Assistant|(xyz\.z3ntu\.)?razergenie|qt6ct|cachyos-pi|(org\.cachyos\.)?(KernelManager|cachyos-kernel-manager|scx-manager)|qv4l2|qvidcap|cmake-gui|lstopo|zenity|yad)$]],
}, { titlebar = true })

utility("telegram-media-viewer", { class = [[^org\.telegram\.desktop$]], title = "^Media viewer$" },
        { size = "1280 800", suppress_event = "fullscreen" })
utility("strawberry-dialogs", {
    class = [[^org\.strawberrymusicplayer\.strawberry$]], initial_title = "negative:^Strawberry Music Player$",
}, { titlebar = true })

hl.window_rule({ name = "steam-games-idle", match = { class = "^steam_app_.*$" }, idle_inhibit = "fullscreen" })
utility("steam-popups", { class = "^steam$", title = "^(Friends List|Steam Settings|Special Offers)$" })
