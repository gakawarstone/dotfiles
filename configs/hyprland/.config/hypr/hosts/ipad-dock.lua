-- Actions for the Quickshell dock on the iPad (components/IpadDock.qml).
local programs = require("programs")

local output = "IPAD"
local dock = {}

-- A tap on the dock leaves the keyboard focus where it was, possibly on another
-- monitor. Find the window that was last used on the iPad.
local function current_window()
    local workspace = hl.get_active_special_workspace(output) or hl.get_active_workspace(output)
    local current
    for _, window in ipairs(workspace and hl.get_workspace_windows(workspace) or {}) do
        if window.mapped and (not current or window.focus_history_id < current.focus_history_id) then
            current = window
        end
    end
    return current
end

-- Moonlight does not move the pointer before the second of two quick taps, so
-- put it back on the dock after focus changes that warp it into a window.
local function keep_pointer(action)
    local position = hl.get_cursor_pos()
    action()
    if position then hl.dispatch(hl.dsp.cursor.move({ x = position.x, y = position.y })) end
end

local function with_window(action)
    local window = current_window()
    if not window then return end
    keep_pointer(function()
        local active = hl.get_active_window()
        if not active or active.address ~= window.address then
            hl.dispatch(hl.dsp.focus({ window = window }))
        end
        action(window)
    end)
end

local function open(command)
    keep_pointer(function() hl.dispatch(hl.dsp.focus({ monitor = output })) end)
    hl.exec_cmd(command)
end

local function layout(message)
    with_window(function() hl.dispatch(hl.dsp.layout(message)) end)
end

local function page(key)
    with_window(function(window)
        -- Foot scrolls its history with Shift and a page key.
        local mods = window.class == "foot" and "SHIFT" or ""
        hl.dispatch(hl.dsp.send_shortcut({ mods = mods, key = key, window = window }))
    end)
end

function dock.launcher() open("qs ipc call launcher toggle") end
function dock.terminal() open(programs.terminal) end
function dock.left() layout("focus l") end
function dock.right() layout("focus r") end
function dock.width() layout("colresize +conf") end
function dock.page_up() page("Prior") end
function dock.page_down() page("Next") end
function dock.close()
    with_window(function(window) hl.dispatch(hl.dsp.window.close({ window = window })) end)
end

return dock
