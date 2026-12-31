local home = assert(os.getenv("HOME"), "HOME is not set")
local scripts = home .. "/.config/hypr/scripts"
local cursor = "Bibata-Modern-Classic"
hl.env("XCURSOR_THEME", cursor)
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", cursor)
hl.env("HYPRCURSOR_SIZE", "24")

hl.on("hyprland.start", function()
    hl.exec_cmd("hyprctl setcursor " .. cursor .. " 24")
    hl.exec_cmd("systemctl --user start skwd-daemon")
    hl.exec_cmd(scripts .. "/startup.sh")

    -- Фокус на основной монитор, если он подключён; иначе на первый доступный.
    local ok, monitors = pcall(hl.get_monitors)
    local target = nil
    if ok and type(monitors) == "table" then
        for _, m in ipairs(monitors) do
            if m.name == "HDMI-A-1" then target = m.name; break end
        end
        if not target and #monitors > 0 then target = monitors[1].name end
    end
    if target then
        pcall(function() hl.dispatch(hl.dsp.focus({ monitor = target })) end)
    end
end)
