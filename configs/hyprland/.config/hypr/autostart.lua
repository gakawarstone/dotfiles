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
	hl.exec_cmd("[workspace 1 silent] zen-browser")
	hl.exec_cmd("[workspace 2 silent] Telegram")
	hl.exec_cmd("[workspace 2 silent] legcord")
	hl.exec_cmd("[workspace 2 silent] thunderbird")
	hl.exec_cmd("[workspace 3 silent] " .. programs.terminal .. " --app-id=herdr -e herdr")
	hl.exec_cmd("hyprctl dispatch workspace 3")
end)
