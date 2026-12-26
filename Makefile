# Fonts are installed by Home Manager (nix/home/gws/arch-fonts.nix).

# Only what cannot come from the Home Manager profile. The Quickshell panel runs
# the system Python and parec, Flatpak needs its system services, and swaylock
# checks the password through the system's PAM.
ARCH_PACKAGES := curl flatpak libpulse python python-pillow swaylock

.PHONY: init bootstrap check check-tests build switch rollback clean
init:
	sudo pacman -S --needed --noconfirm $(ARCH_PACKAGES)

# Optional: INSTALLERS="name ..." and YES=1 to skip pacman's questions.
bootstrap:
	INSTALLERS="$(INSTALLERS)" YES="$(YES)" bash scripts/bootstrap-arch.sh $(ARCH_PACKAGES)

check check-tests build switch rollback clean:
	$(MAKE) -C nix $@

.PHONY: eval
eval:
	@python3 -B tests/eval.py

# Only for the PC: the files in nix/home/gws/apps/local-models/models.nix are large.
.PHONY: models
models:
	bash scripts/download-models.sh
