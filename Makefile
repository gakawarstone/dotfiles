# Fonts are installed by Home Manager (nix/home/gws/arch-fonts.nix).

# System programs that the Arch profile and the Quickshell panel call.
ARCH_PACKAGES := curl flatpak jq python python-pillow libpulse fd uv swaylock

.PHONY: init bootstrap check check-tests build switch rollback clean
init:
	sudo pacman -S --needed --noconfirm $(ARCH_PACKAGES)

# Optional: INSTALLERS="name ..." and YES=1 to skip pacman's questions.
bootstrap:
	INSTALLERS="$(INSTALLERS)" YES="$(YES)" bash scripts/bootstrap-arch.sh $(ARCH_PACKAGES)

check check-tests build switch rollback clean:
	$(MAKE) -C nix $@
