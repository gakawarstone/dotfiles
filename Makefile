# Fonts are installed by Home Manager (nix/home/gws/arch-fonts.nix).

.PHONY: init check build switch
init:
	sudo pacman -S --noconfirm curl flatpak jq python uv swaylock

check build switch:
	$(MAKE) -C nix $@
