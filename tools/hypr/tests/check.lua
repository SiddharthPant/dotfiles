-- Run from the repository root. No compositor, processes or windows required.
local binds, events, rules, startup = {}, {}, {}, {}
local function noop() end
local function dispatcher() return setmetatable({}, { __index = function() return noop end }) end
hl = {
    dsp = dispatcher(), plugin = {}, config = noop, curve = noop, animation = noop, monitor = noop,
    window_rule = function(rule)
        assert(rule["hyprbars:no_bar"] == nil, "plugin unavailable")
        if rule.name then rules[rule.name] = rule end
    end,
    on = function(event, fn)
        events[event] = fn
        return { remove = function() events[event] = nil end }
    end,
    timer = function(fn) events.timeout = fn end,
    exec_cmd = function(cmd, rules)
        assert(not startup[cmd], "duplicate startup command: " .. cmd)
        startup[cmd] = rules and rules.workspace or true
    end,
    bind = function(key, action, flags)
        assert(not binds[key], "duplicate " .. key)
        assert(flags.description:find(" | "), "missing shortcut label for " .. key)
        binds[key] = { action = action, repeatable = flags.repeating }
    end,
}
hl.dsp.window, hl.dsp.group, hl.dsp.workspace = dispatcher(), dispatcher(), dispatcher()
hl.dsp.exec_cmd = function(cmd) return cmd end
package.path = "tools/hypr/linux/?.lua"
require("hyprland")
assert(binds["SUPER + B"].action == "/usr/bin/ardia")
assert(binds["SUPER + SHIFT + E"].action == "qs ipc call power confirmLogout")
assert(binds["SUPER + SHIFT + V"].action == "qs ipc call clipboard toggle")
assert(not binds.XF86AudioMute.repeatable and not binds.XF86AudioMicMute.repeatable)
assert(binds.XF86AudioRaiseVolume.repeatable and binds.XF86AudioLowerVolume.repeatable)
assert(rules["ardia-pip"] and rules["ardia-pip"].float and rules["ardia-pip"].pin)
assert(rules["ardia-pip"].keep_aspect_ratio and rules["ardia-pip"].no_initial_focus)
assert(rules["ardia-pip"].match.class == "^ardia-pip-.*$")
assert(type(rules["ardia-pip"].size) == "table" and type(rules["ardia-pip"].move) == "table")

events["hyprland.start"]()
assert(startup["/usr/bin/ardia"] == "1 silent")
assert(startup["t3code-nightly"] == "1 silent")
assert(startup.ghostty == "2 silent")
assert(startup["nautilus --new-window"] == "special:scratch silent")
assert(startup["spotify-launcher"] == "special:scratch silent")
assert(not startup.firefox)

-- Run the actual popup dispatch against absent, reused and valid addresses.
local file = assert(io.open("tools/quickshell/linux/WindowPopup.qml"))
local popup = file:read("a")
file:close()
local template = assert(popup:match("const request = `([^`]+)`"))
for _, name in ipairs({ "close", "kill" }) do
    local action = assert(popup:match('runOnWindow%("(hl%.dispatch%(hl%.dsp%.window%.' .. name .. '[^"]+)"'))
    local code = template:gsub("${win.address}", "0x12"):gsub("${win.stableId}", "ab"):gsub("${action}", action)
    local target, acted
    hl.get_window = function(addr) assert(addr == "address:0x12"); return target end
    hl.dsp.window[name] = function(opts) return opts.window end
    hl.dispatch = function(w) acted = w end
    local run = assert(load("return " .. code, "popup", "t", { hl = hl }))()
    run()
    target = { mapped = true, stable_id = "cd" }
    run()
    assert(not acted)
    target.stable_id = "ab"
    run()
    assert(acted == target)
end

-- A paste must never follow a change of focus to another window.
local clip = assert(io.open("tools/quickshell/linux/Clipboard.qml"))
local paste = assert(clip:read("a"):match("Hyprland%.dispatch%(`([^`]+)`%)"))
clip:close()
paste = paste:gsub("${w.stableId}", "123"):gsub("${mods}", "CTRL")
local current, sent
hl.get_active_window = function() return current end
hl.dsp.send_shortcut = function(opts) return opts end
hl.dispatch = function(opts) sent = opts end
local run = assert(load("return " .. paste, "paste", "t", { hl = hl }))()
run()
current = { stable_id = "456" }
run()
assert(not sent)
current.stable_id = "123"
run()
assert(sent.window == current and sent.mods == "CTRL" and sent.key == "v")
