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

    -- Place only the initial windows. Later launches follow the active workspace.
    hl.exec_cmd("/usr/bin/ardia", { workspace = "1 silent" })
    hl.exec_cmd("t3code-nightly", { workspace = "1 silent" })
    hl.exec_cmd("ghostty", { workspace = "2 silent" })
    hl.exec_cmd("nautilus --new-window", { workspace = "special:scratch silent" })
    hl.exec_cmd("spotify-launcher", { workspace = "special:scratch silent" })
end)
