local path = os.getenv("HOME") .. "/Library/Logs/mpv.log"

mp.enable_messages("warn")
mp.register_event("log-message", function(event)
    local file = io.open(path, "a")
    if not file then return end
    local line = event.text:gsub("[\r\n]+$", "")
    file:write(os.date("[%Y-%m-%d %H:%M:%S]"), " [", event.level,
        "] [", event.prefix, "] ", line, "\n")
    file:close()
end)
