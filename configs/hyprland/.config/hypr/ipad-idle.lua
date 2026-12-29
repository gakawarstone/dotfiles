-- Monitor focus follows both pointer crossings and keyboard workspace switches.
-- Moonlight can disconnect without removing the IPAD output.
local asleep = false
local timer

local function power(action, monitor)
    hl.dispatch(hl.dsp.dpms({ action = action, monitor = monitor }))
end

local function resume()
    -- hypridle also resumes after an inhibited timeout, even on iPad input.
    power("on", asleep and "IPAD" or nil)
end

local function sleepDesktop()
    timer:set_enabled(false)
    local active = hl.get_active_monitor()
    if not active or active.name ~= "IPAD" or not active.dpms_status then return end

    asleep = true
    for _, monitor in ipairs(hl.get_monitors()) do
        if monitor.name ~= "IPAD" then power("off", monitor.name) end
    end
    -- Hyprland uses the last DPMS action as its global wake-on-input flag.
    -- Leave it on so typing or moving the pointer on IPAD won't wake all outputs.
    resume()
end

local function leave()
    if timer then timer:set_enabled(false) end
    if asleep then
        asleep = false
        resume()
    end
end

local function focus(monitor)
    if monitor and monitor.name == "IPAD" then
        if asleep then return end
        if timer then
            timer:set_enabled(true)
        else
            -- A repeat timer can be rearmed after firing.
            timer = hl.timer(sleepDesktop, { type = "repeat", timeout = 15 * 60 * 1000 })
        end
    else
        leave()
    end
end

hl.on("monitor.focused", focus)
hl.on("monitor.removed", function(monitor)
    if monitor.name == "IPAD" then leave() end
end)
hl.on("config.reloaded", function()
    local ipad = hl.get_monitor("IPAD")
    if ipad and ipad.dpms_status then
        -- Preserve an already sleeping desktop across configuration reloads.
        for _, monitor in ipairs(hl.get_monitors()) do
            if monitor.name ~= "IPAD" and not monitor.dpms_status then asleep = true end
        end
    end
    focus(hl.get_active_monitor())
end)

return { resume = resume }
