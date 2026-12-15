hl.window_rule({
    name = "zen-no-auto-group",
    match = { class = "^zen$" },
    group = "barred",
})

hl.window_rule({
    name = "legcord-workspace",
    match = { class = "^legcord$" },
    workspace = "2 silent",
    group = "barred",
})

hl.window_rule({
    name = "rdr2-fullscreen",
    match = {
        class = "^(steam_app_1174180|RDR2\\.exe)$",
        title = "^Red Dead Redemption 2$",
    },
    fullscreen = true,
})

hl.window_rule({
    name = "ps5-launch-window",
    match = { class = "^org\\.quickshell$", title = "^Запуск PS5 Pro$" },
    float = true,
    center = true,
    group = "barred",
})

-- FLiNG starts with a generic title and sets the game name after opening.
local function move_gta3_trainer(window)
    if not window or not window.mapped or not window.xwayland
        or not window.title:match("^Grand Theft Auto III: The Definitive Edition .+ Trainer$") then
        return
    end

    local workspace = "special:magic"
    if window.workspace and window.workspace.name ~= workspace then
        hl.dispatch(hl.dsp.window.move({ window = window, workspace = workspace, follow = false }))
    end
end

hl.on("window.open", move_gta3_trainer)
hl.on("window.title", move_gta3_trainer)

hl.window_rule({
    name = "gta-vice-city-stories-fullscreen",
    match = { class = "^steam_proton$", title = "^GTA Vice City Stories v.*" },
    fullscreen = true,
})

-- Wine sets the game title after creating its window.
hl.on("window.title", function(window)
    if window and window.mapped and window.class == "steam_proton"
        and window.title:match("^GTA Vice City Stories v") then
        hl.dispatch(hl.dsp.window.fullscreen({ window = window, mode = "fullscreen", action = "set" }))
    end
end)
