local ipad = { name = "IPAD", dpms_status = true }
local left = { name = "DP-1", dpms_status = true }
local right = { name = "HDMI-A-1", dpms_status = true }
local monitors = { left, right }
local active = left
local events, timer, actions = {}, {}, {}

local hl = {
    on = function(event, fn) events[event] = fn end,
    timer = function(callback, opts)
        timer.enabled = true
        assert(opts.timeout == 900000 and opts.type == "repeat")
        timer.fire = callback
        function timer:set_enabled(enabled) self.enabled = enabled end
        return timer
    end,
    get_monitors = function() return monitors end,
    get_monitor = function(name)
        for _, m in ipairs(monitors) do if m.name == name then return m end end
    end,
    get_active_monitor = function() return active end,
    dsp = { dpms = function(args) return args end },
    dispatch = function(args)
        actions[#actions + 1] = args
        for _, m in ipairs(monitors) do
            if not args.monitor or args.monitor == m.name then m.dpms_status = args.action == "on" end
        end
    end,
}

local function loadConfig()
    local module = assert(loadfile("configs/hyprland/.config/hypr/ipad-idle.lua", "t", { hl = hl, ipairs = ipairs }))()
    events["config.reloaded"]()
    return module
end

local function focus(monitor)
    events["monitor.focused"](monitor)
    active = monitor
end

local idle = loadConfig()
assert(not timer.enabled and #actions == 0)
idle.resume()
assert(actions[1].monitor == nil and actions[1].action == "on")
monitors[3] = ipad
focus(ipad)
assert(timer.enabled)
focus(right)
assert(not timer.enabled and #actions == 1)
focus(ipad)
assert(timer.enabled)
timer.fire()
assert(not timer.enabled and not left.dpms_status and not right.dpms_status and ipad.dpms_status)
assert(actions[#actions].action == "on" and actions[#actions].monitor == "IPAD")
idle = loadConfig()
assert(not timer.enabled)
idle.resume()
assert(not left.dpms_status and not right.dpms_status and ipad.dpms_status)
focus(left)
assert(left.dpms_status and right.dpms_status and not timer.enabled)
focus(ipad)
timer.fire()
monitors[3] = nil
events["monitor.removed"](ipad)
assert(left.dpms_status and right.dpms_status and not timer.enabled)
print("iPad idle tests passed")
