-- Hyprland 0.57+ Lua. Each monitor can be used alone or on either port.
hl.monitor({ output = "desc:Acer Technologies X34 GS", mode = "3440x1440@144", position = "auto-left", scale = 1 })
hl.monitor({ output = "desc:LG Electronics LG HDR 4K", mode = "3840x2160@60", position = "auto-right", scale = 1.5 })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

require("appearance")
require("keybinds")
require("rules")

hl.on("hyprland.start", function()
    hl.exec_cmd("hyprctl setcursor Adwaita 24")
    hl.exec_cmd("uwsm app -- quickshell")
    hl.exec_cmd("uwsm app -- hypridle")

    -- Map Firefox before its tiled neighbor, even on slow launches. If it
    -- fails to open, still start the terminal once.
    local waiting
    local function start_terminal()
        if not waiting then return end
        waiting:remove()
        waiting = nil
        hl.exec_cmd("ghostty", { workspace = "1", group = "new" })
    end
    waiting = hl.on("window.open", function(win)
        if win and win.class == "firefox" then start_terminal() end
    end)
    hl.timer(start_terminal, { timeout = 5000, type = "oneshot" })
    hl.exec_cmd("firefox", { workspace = "1 silent", group = "barred" })
    hl.exec_cmd("nautilus", { workspace = "special:scratch silent" })
end)
