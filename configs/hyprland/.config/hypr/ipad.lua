-- iPad Air M2 11-inch, to the right of the two desktop monitors.
hl.monitor({
    output = "IPAD",
    mode = "2360x1640@60",
    position = "5120x0",
    scale = 2,
})

hl.workspace_rule({
    workspace = "5",
    monitor = "IPAD",
    default = true,
    layout = "scrolling",
    gaps_out = 8,
})

hl.window_rule({
    name = "ipad-full-width",
    match = { workspace = "5" },
    scrolling_width = 1.0,
})

-- Created by nix/home/gws/services/ipad-touch.py.
hl.device({ name = "ipad-touch", output = "IPAD" })
