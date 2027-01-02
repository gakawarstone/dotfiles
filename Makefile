# Fonts are installed by Home Manager (nix/home/gws/arch-fonts.nix).

# Only what cannot come from the Home Manager profile. The Quickshell panel runs
# the system Python and parec, Flatpak needs its system services, and swaylock
# checks the password through the system's PAM.
ARCH_PACKAGES := curl flatpak libpulse python python-pillow swaylock

.PHONY: init bootstrap check-overrides check-packages check check-tests check-laptop-builds build switch rollback clean upgrade
init:
	sudo pacman -S --needed --noconfirm $(ARCH_PACKAGES)
	sudo bash scripts/install-swaylock-pam.sh

# Optional: INSTALLERS="name ..." and YES=1 to skip pacman's questions.
bootstrap:
	INSTALLERS="$(INSTALLERS)" YES="$(YES)" bash scripts/bootstrap-arch.sh $(ARCH_PACKAGES)

# Reports links and programs in the home directory that bypass this repository.
check-overrides:
	@bash scripts/check-overrides.sh

# Compares the pacman packages on the PC with scripts/arch-packages.txt.
check-packages:
	@bash scripts/arch-packages.sh diff

check check-tests check-laptop-builds build switch rollback clean:
	$(MAKE) -C nix $@

# Fast-forwards master from GitHub and applies it. Stops on local changes.
upgrade:
	@bash scripts/upgrade.sh
	@$(MAKE) --no-print-directory switch

# Only for the PC: the files in nix/home/gws/apps/local-models/models.nix are large.
.PHONY: models
models:
	bash scripts/download-models.sh

.PHONY: iso iso-full iso-lite
iso: iso-full
iso-full: ISO_PACKAGE = gklaptop-iso
iso-lite: ISO_PACKAGE = gklaptop-iso-lite
iso-full iso-lite:
	@test "$(CONFIGURATION)" = gklaptop || { echo "Use make iso CONFIGURATION=gklaptop"; exit 1; }
	nix build --no-update-lock-file .#$(ISO_PACKAGE) -o result-$(ISO_PACKAGE)
