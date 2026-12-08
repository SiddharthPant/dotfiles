-- Clear watch_later when a video finishes (keeps save-position-on-quit working
-- for unfinished files without trapping finished videos at EOF under keep-open=yes),
-- auto-unpause when advancing from EOF, and restart from 0:00 on play-pause at EOF.

local paused_at_eof = false

mp.observe_property("eof-reached", "bool", function(_, eof)
    if eof then
        paused_at_eof = true
        mp.command("delete-watch-later-config")
        mp.set_property_bool("save-position-on-quit", false)
    end
end)

mp.register_event("seek", function()
    if not mp.get_property_bool("eof-reached") then
        paused_at_eof = false
        mp.set_property_bool("save-position-on-quit", true)
    end
end)

mp.register_event("start-file", function()
    mp.set_property_bool("save-position-on-quit", true)
    if paused_at_eof then
        paused_at_eof = false
        mp.set_property_bool("pause", false)
    end
end)

mp.observe_property("pause", "bool", function(_, paused)
    if paused == false and mp.get_property_bool("eof-reached") then
        paused_at_eof = false
        mp.set_property_bool("save-position-on-quit", true)
        mp.commandv("seek", 0, "absolute")
    end
end)

mp.add_key_binding(nil, "play-pause", function()
    if mp.get_property_bool("eof-reached") then
        paused_at_eof = false
        mp.set_property_bool("save-position-on-quit", true)
        mp.commandv("seek", 0, "absolute")
        mp.set_property_bool("pause", false)
    else
        mp.command("cycle pause")
    end
    mp.command("script-binding uosc/flash-pause-indicator")
end)
