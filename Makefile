# Fonts are installed by Home Manager (nix/home/gws/arch-fonts.nix).

.PHONY: init switch
init:
	sudo pacman -S --noconfirm curl flatpak jq python uv swaylock

switch:
	$(MAKE) -C nix switch
