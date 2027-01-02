local home = os.getenv("HOME") or ""
local path
if mp.get_property("platform") == "darwin" then
    path = home .. "/Library/Logs/mpv.log"
else
    local state = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
    path = state .. "/mpv.log"
end

mp.enable_messages("warn")
mp.register_event("log-message", function(event)
    local file = io.open(path, "a")
    if not file then return end
    local line = event.text:gsub("[\r\n]+$", "")
    file:write(os.date("[%Y-%m-%d %H:%M:%S]"), " [", event.level,
        "] [", event.prefix, "] ", line, "\n")
    file:close()
end)
