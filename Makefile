# Fonts are installed by Home Manager (nix/home/gws/arch-fonts.nix).

.PHONY: init check check-tests build switch clean
init:
	sudo pacman -S --needed --noconfirm curl flatpak jq python python-pillow libpulse fd uv swaylock

check check-tests build switch clean:
	$(MAKE) -C nix $@

# Only for the PC: the files in nix/home/gws/apps/local-models/models.nix are large.
.PHONY: models
models:
	bash scripts/download-models.sh
