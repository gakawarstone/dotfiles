# Fonts are installed by Home Manager (nix/home/gws/arch-fonts.nix).

.PHONY: init check check-tests build switch
init:
	sudo pacman -S --needed --noconfirm curl flatpak jq python python-pillow libpulse fd uv swaylock

check check-tests build switch:
	$(MAKE) -C nix $@
