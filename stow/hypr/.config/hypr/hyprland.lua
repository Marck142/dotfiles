-- Точка входа Lua-конфига Hyprland.
-- Проверка: Hyprland --verify-config -c ~/.config/hypr/hyprland.lua

-- hyprpm stores plugin binaries outside the dotfiles. Load them explicitly
-- so they survive a fresh login and a Hyprland reload.
local user = assert(os.getenv("USER"), "USER is not set")
local plugin_dir = "/var/cache/hyprpm/" .. user
local state = require("lua57.configs.state")
local function load_plugin(relative_path)
    local path = plugin_dir .. "/" .. relative_path
    local file = io.open(path, "r")
    if file then
        file:close()
        hl.permission({ binary = path, type = "plugin", mode = "allow" })
        hl.plugin.load(path)
    end
end

local function load_user_plugin(relative_path)
    local path = assert(os.getenv("HOME")) .. "/.local/lib/hyprland/" .. relative_path
    local file = io.open(path, "r")
    if file then
        file:close()
        hl.permission({ binary = path, type = "plugin", mode = "allow" })
        hl.plugin.load(path)
    end
end

if state.animations then
    load_plugin("hyprland-plugins/hyprfocus.so")
    load_plugin("dynamic-cursors/dynamic-cursors.so")
    load_plugin("omarchy-fx/omarchy-fx.so")
    load_plugin("HyprGlass/hyprglass.so")
    -- Обзор воркспейсов (сетка 4x4). На этой машине лежит локально собранный
    -- ~/.local/lib/hyprland/hyprexpo.so; на чистой установке берём из hyprpm.
    local local_hyprexpo = os.getenv("HOME") .. "/.local/lib/hyprland/hyprexpo.so"
    local local_hyprexpo_file = io.open(local_hyprexpo, "r")
    if local_hyprexpo_file then
        local_hyprexpo_file:close()
        load_user_plugin("hyprexpo.so")
    else
        load_plugin("hyprexpo/hyprexpo.so")
    end
end

require("lua57.configs.settings")
require("lua57.configs.decoration")
require("lua57.configs.exec")
require("lua57.configs.wrules")
require("lua57.configs.keybinds")
require("lua57.configs.environment")
require("lua57.configs.monitor")
require("lua57.configs.animation")

-- При подключении/отключении монитора пересобираем span-раскладку обоев
-- (на одном мониторе включается перекат, на двух — статичное продолжение).
hl.on("monitor.added", function()
    hl.exec_cmd(assert(os.getenv("HOME")) .. "/.local/bin/skwd_v2_parallax --refresh")
end)
hl.on("monitor.removed", function()
    hl.exec_cmd(assert(os.getenv("HOME")) .. "/.local/bin/skwd_v2_parallax --refresh")
end)
