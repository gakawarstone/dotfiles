.PHONY: check check-tests check-build check-laptop-builds fmt fmt-check build test switch rollback switch-install-bootloader update clean verify-host verify-configuration

# An explicit CONFIGURATION wins. Otherwise the machine decides, and only for
# targets that need it: the checks also run elsewhere.
CONFIGURATION ?= $(or $(shell bash ../scripts/detect-configuration.sh),$(error No configuration selected))
HARDWARE_CONFIG = hosts/$(CONFIGURATION)/hardware-configuration.nix
CHECK_OPTIONS := --max-jobs 2 --cores 2
BUILD_OPTIONS_gklaptop := $(CHECK_OPTIONS)
BUILD_OPTIONS = $(BUILD_OPTIONS_$(CONFIGURATION))

check: fmt-check
	cd .. && nix flake check --no-build --no-update-lock-file

check-tests:
	cd .. && nix build -L --no-link --no-update-lock-file .#checks.x86_64-linux.test-suite $(CHECK_OPTIONS)

check-build:
	cd .. && nix flake check --no-update-lock-file $(CHECK_OPTIONS)

check-laptop-builds:
	python3 scripts/laptop-builds.py

fmt:
	cd .. && nix fmt --no-update-lock-file

fmt-check:
	cd .. && nix build --no-link --no-update-lock-file .#checks.x86_64-linux.formatting

# Targets below that depend on verify-host directly exist only for NixOS.
verify-host:
	@case "$(CONFIGURATION)" in *@*) \
		echo "$(CONFIGURATION) is not a NixOS host. Pass CONFIGURATION=<host>."; \
		exit 1 ;; \
	esac
	@test -f "$(HARDWARE_CONFIG)" || { \
		echo "Missing $(HARDWARE_CONFIG)"; \
		echo "Copy the generated hardware configuration from the NixOS target first."; \
		exit 1; \
	}
	@if rg -q '^# This is a fake placeholder hardware configuration' "$(HARDWARE_CONFIG)"; then \
		echo "Replace the placeholder in $(HARDWARE_CONFIG) before building or activating this host."; \
		exit 1; \
	fi

verify-configuration:
	@case "$(CONFIGURATION)" in *@*) ;; *) $(MAKE) --no-print-directory verify-host CONFIGURATION="$(CONFIGURATION)" ;; esac

# DRY_RUN=1 with switch or rollback shows the changes without applying them.
build switch: verify-configuration
build switch rollback:
	@bash ../scripts/generation.sh $@ "$(CONFIGURATION)" $(BUILD_OPTIONS)

test: verify-host
	cd .. && sudo nixos-rebuild test --flake ".#$(CONFIGURATION)" $(BUILD_OPTIONS)

clean:
	bash ../scripts/clean-user-caches.sh
	@bash ../scripts/generation.sh clean "$(CONFIGURATION)"
	sudo nix-collect-garbage
	sudo nix store optimise

switch-install-bootloader: verify-host
	cd .. && sudo nixos-rebuild switch --install-bootloader --flake ".#$(CONFIGURATION)" $(BUILD_OPTIONS)

update:
	cd .. && nix flake update
