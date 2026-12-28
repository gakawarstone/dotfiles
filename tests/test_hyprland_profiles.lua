local root = "configs/hyprland/.config/hypr/"
local file = assert(io.open(root .. "hyprland.lua"))
local source = file:read("*a")
file:close()
local selection = assert(source:match('^(.-)hl.env%("XCURSOR_SIZE"'))

local function host(name)
    local env = { io = { open = function()
        return { read = function() return name end, close = function() end }
    end } }
    return assert(loadfile(root .. "host.lua", "t", env))()
end

for _, case in ipairs({
    { "archlinux", "hosts.pc" },
    { "gkpc", "hosts.pc" },
    { "gklaptop", "hosts.laptop" },
    { "unknown", false },
}) do
    local required = {}
    local env = setmetatable({
        require = function(name)
            if name == "host" then return host(case[1]) end
            required[#required + 1] = name
            return {}
        end,
    }, { __index = _G })
    assert(load(selection, "hyprland", "t", env))()
    assert(required[3] == (case[2] or nil), case[1])
    assert(#required == (case[2] and 3 or 2), case[1])
end

local required = {}
local monitor_count = 0
local workspace_rules = {}
local layer_rules = {}
local startup
local started_commands = {}
local programs = assert(loadfile(root .. "programs.lua"))()

-- Register the shared bindings together. A shortcut can be free in the main
-- file but already in use by the scrolling or grouping module.
local bindings
local hostname
local function noop() end
local function command(value) return value end
local bindings_env = setmetatable({
    hl = {
        env = noop, on = noop, config = noop, curve = noop, animation = noop, gesture = noop,
        bind = function(key, action)
            key = key:upper():gsub("%s+", "")
            assert(not bindings[key], "duplicate shortcut " .. key)
            bindings[key] = action or true
        end,
        dsp = {
            exec_cmd = command, global = command, layout = command, exit = noop, focus = noop,
            window = { close = noop, float = noop, move = noop, drag = noop, resize = noop },
            workspace = { toggle_special = noop },
            group = { toggle = noop, next = noop, prev = noop, lock_active = noop },
        },
    },
}, { __index = _G })
function bindings_env.require(name)
    if name == "programs" then return programs end
    if name == "host" then return host(hostname) end
    if name == "scrolling" or name == "groups" then
        return assert(loadfile(root .. name .. ".lua", "t", bindings_env))()
    end
    return {}
end
for _, name in ipairs({ "archlinux", "gklaptop" }) do
    hostname = name
    bindings = {}
    assert(loadfile(root .. "hyprland.lua", "t", bindings_env))()
    assert(bindings["SUPER+SPACE"] == "qs ipc call launcher toggle")
    assert(bindings["SUPER+L"] == "focus r")
    assert(bindings["SUPER+ESCAPE"] == "lock")
    -- Dictation is only installed on the PC.
    assert((bindings["SUPER+J"] ~= nil) == (name == "archlinux"), name)
end

local env = setmetatable({
    hl = {
        monitor = function() monitor_count = monitor_count + 1 end,
        device = function() end,
        layer_rule = function() end,
        workspace_rule = function(rule) workspace_rules[#workspace_rules + 1] = rule end,
        layer_rule = function(rule) layer_rules[rule.name] = rule end,
        on = function(event, callback)
            assert(event == "hyprland.start" and startup == nil)
            startup = callback
        end,
        exec_cmd = function(command) started_commands[#started_commands + 1] = command end,
    },
    require = function(name)
        required[name] = true
        if name == "programs" then return programs end
    end,
}, { __index = _G })
assert(loadfile(root .. "hosts/pc.lua", "t", env))()
assert(required.autostart and required.workspaces and required.ipad)
assert(required["hosts.pc-window-rules"])
required = {}
monitor_count = 0
workspace_rules = {}
assert(loadfile(root .. "hosts/laptop.lua", "t", env))()
local still = assert(layer_rules["screenshot-still"])
assert(still.match.namespace == "^still$" and still.no_anim == true)
assert(required.programs)
required.programs = nil
assert(next(required) == nil, "laptop must not load the PC startup modules")
assert(#started_commands == 0, "laptop must wait until Hyprland starts")
assert(startup, "laptop must register startup for the panel and wallpaper")()
assert(#started_commands == 3)
assert(started_commands[1] == "quickshell --no-duplicate")
assert(started_commands[2] == "hyprpaper")
assert(started_commands[3] == programs.start_session_services)
for _, service in ipairs({ "awatcher.service", "hypridle.service" }) do
    assert(started_commands[3]:find(service, 1, true), service)
end
assert(monitor_count == 0, "laptop profile must not configure external monitors")
assert(#workspace_rules == 2, "laptop profile must define two workspace rules")
local scrolling_workspaces = {}
for _, rule in ipairs(workspace_rules) do
    assert(rule.layout == "scrolling", "laptop workspace must use scrolling")
    assert(rule.monitor == nil, "laptop workspace must not be assigned to a monitor")
    scrolling_workspaces[rule.workspace] = true
end
assert(scrolling_workspaces["3"] and scrolling_workspaces["4"], "laptop workspaces 3 and 4 must use scrolling")

for _, case in ipairs({ { "archlinux", 6 }, { "gkpc", 6 }, { "gklaptop", 100 } }) do
    local groupbar
    local group_env = setmetatable({
        require = function(name) return name == "host" and host(case[1]) or {} end,
        hl = {
            config = function(config) groupbar = config.group.groupbar end,
            bind = function() end,
            dsp = {
                group = { toggle = function() end, next = function() end, prev = function() end, lock_active = function() end },
                window = { move = function() end },
            },
        },
    }, { __index = _G })
    assert(loadfile(root .. "groups.lua", "t", group_env))()
    assert(groupbar.priority == case[2], case[1])
end

local rules = {}
local window_events = {}
local function emit(event, window)
    for _, callback in ipairs(window_events[event]) do callback(window) end
end
local dispatched
local rules_env = setmetatable({
    hl = {
        window_rule = function(rule) rules[rule.name] = rule end,
        on = function(event, callback)
            window_events[event] = window_events[event] or {}
            table.insert(window_events[event], callback)
        end,
        dispatch = function(action) dispatched = action end,
        dsp = { window = {
            move = function(action) return action end,
            fullscreen = function(action) return action end,
        } },
    },
}, { __index = _G })
assert(loadfile(root .. "hosts/pc-window-rules.lua", "t", rules_env))()
if arg[1] then
    assert(loadfile(arg[1], "t", rules_env))()
    assert(rules["rdr2-fullscreen"].fullscreen)
end
assert(rules["ps5-launch-window"].float)
local trainer = { mapped = true, xwayland = true, title = "FLiNG Trainer", workspace = { name = "1" } }
emit("window.open", trainer)
assert(dispatched == nil)
trainer.title = "Grand Theft Auto III: The Definitive Edition v1.0 Trainer"
emit("window.title", trainer)
assert(dispatched.window == trainer and dispatched.workspace == "special:magic" and dispatched.follow == false)
local game = { mapped = true, class = "steam_proton", title = "GTA Vice City Stories v1" }
emit("window.title", game)
assert(dispatched.window == game and dispatched.mode == "fullscreen" and dispatched.action == "set")
print("Hyprland profile tests passed")
