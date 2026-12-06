local programs = require("programs")

hl.on("hyprland.start", function()
	-- Plain Hyprland does not start graphical-session.target.
	hl.exec_cmd([[
		if systemctl --user --quiet is-enabled awatcher.service &&
			! (command -v uwsm >/dev/null && uwsm check is-active); then
			systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE &&
				systemctl --user restart awatcher.service
		fi
	]])
	hl.exec_cmd("systemctl --user stop dunst.service")
	hl.exec_cmd("quickshell & hyprpaper")
	hl.exec_cmd("~/.config/hypr/autostart-zen", { workspace = "1 silent" })
	hl.exec_cmd("[workspace 2 silent] Telegram")
	hl.exec_cmd("thunderbird", { workspace = "2 silent", group = "new" })
	hl.exec_cmd("~/.config/hypr/autostart-legcord", { workspace = "2 silent" })
	hl.exec_cmd(programs.terminal .. " --app-id=herdr -e herdr", { workspace = "3 silent", group = "new" })
	hl.exec_cmd("~/.config/hypr/autostart-t3code", { workspace = "3 silent", group = "invade" })
	hl.dispatch(hl.dsp.focus({ workspace = 3 }))
end)
