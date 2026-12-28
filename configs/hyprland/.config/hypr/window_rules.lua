hl.window_rule({
    name = "dot-window",
    match = { class = "^chrome-chatgpt\\.com__dots-Default$" },
    float = true,
    center = true,
    size = { 600, 870 },
    group = "barred",
})

hl.window_rule({
    name = "energy-meter-window",
    match = { class = "^org\\.quickshell$", title = "^Energy Meter$" },
    float = true,
    center = true,
    size = { 650, 670 },
    group = "barred",
})

hl.window_rule({
    name = "kaufland-window",
    match = { class = "^org\\.quickshell$", title = "^Акции Kaufland$" },
    float = true,
    center = true,
    group = "barred",
})

hl.window_rule({
    name = "dictation-window",
    match = { class = "^org\\.quickshell$", title = "^Dictation$" },
    float = true,
    center = true,
    group = "barred",
})

hl.window_rule({
    name = "parcel-tracker-window",
    match = { class = "^org\\.quickshell$", title = "^Parcel Tracker$" },
    float = true,
    center = true,
    group = "barred",
})

hl.window_rule({
    name = "screen-time-window",
    match = { class = "^org\\.quickshell$", title = "^Screen Time$" },
    float = true,
    center = true,
    size = { 650, 670 },
    group = "barred",
})

hl.window_rule({
    name = "smart-gaps-borders-tv1",
    match = { workspace = "w[tv1]" },
    border_size = 0,
})

-- Hide the annoying close and minimize buttons in T3 Code.
hl.window_rule({
    name = "t3code-hide-window-controls",
    match = { class = "^(t3code|com\\.t3tools\\.T3Code)$" },
    fullscreen_state = "0 2",
})

hl.window_rule({
    name = "ignore-maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name = "xwayland-nofocus",
    match = {
        class = "^$",
        title = "^$",
        xwayland = true,
    },
    no_focus = true,
})

hl.window_rule({
    name = "full-width-agent-apps",
    match = { class = "^(herdr|t3code|com\\.t3tools\\.T3Code)$" },
    scrolling_width = 1.0,
})

-- Hyprland does not see gamepads, so a game played with one looks idle.
hl.window_rule({
    name = "keep-awake-game",
    match = { class = "^(steam_app_.*|steam_proton|gamescope|.*\\.exe)$" },
    idle_inhibit = "focus",
})

-- Films and games, including Remote Play and games without a known class.
hl.window_rule({
    name = "keep-awake-fullscreen",
    match = { fullscreen = true },
    idle_inhibit = "fullscreen",
})

-- With PS5 PRO HDMI, the picture comes over the cable and this window only
-- forwards the controller, so it need not be fullscreen or focused.
hl.window_rule({
    name = "keep-awake-remote-play",
    match = { class = "^(chiaki-ng|chiaki-ng-framegen|io\\.github\\.streetpea\\.Chiaki4deck)$" },
    idle_inhibit = "always",
})

-- Show the frozen screen from bins/screen at once, without a fade over live popups.
hl.layer_rule({
    name = "screenshot-freeze",
    match = { namespace = "^hyprpicker$" },
    no_anim = true,
})

-- Remove the slurp overlay at once, so that it does not fade out in the capture.
hl.layer_rule({
    name = "screenshot-selection",
    match = { namespace = "^selection$" },
    no_anim = true,
})

-- The editable checkout can be loaded before the first Home Manager switch.
local config = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local game_rules = loadfile(config .. "/dotfiles/game-rules.lua")
if game_rules then game_rules() end
