local programs = require("programs")

hl.workspace_rule({ workspace = "3", layout = "scrolling" })
hl.workspace_rule({ workspace = "4", layout = "scrolling" })

hl.layer_rule({
    name = "screenshot-still",
    match = { namespace = "^still$" },
    no_anim = true,
})

hl.on("hyprland.start", function()
    hl.exec_cmd("quickshell --no-duplicate")
    hl.exec_cmd("hyprpaper")
    hl.exec_cmd(programs.start_session_services)
end)
