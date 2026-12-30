# Secrets with sops-nix

Secrets live encrypted under `secrets/`. The laptop decrypts them at NixOS
activation into `/run/secrets/`; the Arch PC uses Home Manager, see
[Arch PC](#arch-pc). Never put plaintext secrets in `.nix` files — anything
in the Nix store is world-readable.

Run SOPS commands from `~/dotfiles/nix` so `.sops.yaml` and the `secrets/`
paths refer to this directory. The flake is in the parent repository root.

## Layout

- `~/.config/sops/age/keys.txt` — personal age key, used for editing and, on the
  Arch PC, for decryption. Never commit.
- `.sops.yaml` — maps pubkeys to files under `secrets/`.
- `secrets/wakatime.cfg` — encrypted WakaTime configuration.
- `home/gws/secrets.nix` — declares the laptop's personal secrets and their destinations, including WakaTime and tgsend.
- `home/gws/arch-secrets.nix` — declares the Arch PC's subset: Git identities, GitLab, WakaTime and tgsend.
- `secrets/gitlab-hs-flensburg.json` — encrypted HS Flensburg GitLab credential.
- `secrets/git-default-identity.cfg` and `secrets/hsflensburg-identity.cfg` — encrypted Git identities.
- `home/gws/git.nix` — shared Git settings and the GitHub and GitLab credential helpers.
- `secrets/ssh-oracle.cfg` — encrypted Oracle SSH connection details.
- `home/gws/ssh.nix` — includes the decrypted SSH configuration from `/run/secrets/ssh-oracle`.
- `modules/services/eduroam.nix` — installs the eduroam profile and CA certificate.
- `modules/system/secrets.nix` — imports the sops-nix NixOS module.

## Usage

Edit or add secrets (opens decrypted in $EDITOR, re-encrypts on save):

    nix shell nixpkgs#sops -c sops \
      --input-type binary --output-type binary secrets/wakatime.cfg

Reference a secret in a module:

    sops.secrets.wakatime = {
      sopsFile = ../../secrets/wakatime.cfg;
      format = "binary";
      path = "/home/gws/.wakatime.cfg";
      owner = "gws";
      group = "users";
      mode = "0600";
    };

Path for use in other config: `config.sops.secrets.wakatime.path`.

Apply and verify:

    sudo nixos-rebuild switch --flake ..#gklaptop

The decrypted file is owned by `gws`, readable only by that user, and is not
copied into the Nix store.

Per-secret options: owner/group/mode, `restartUnits`, etc.

## Arch PC

The standalone `gws@arch` profile uses the sops-nix Home Manager module. The
user service `sops-nix` decrypts the secrets with the personal age key into
`$XDG_RUNTIME_DIR/secrets.d` and links them from `~/.config/sops-nix/secrets/`.
`~/.wakatime.cfg` and `~/.config/tgsend/.env` point there.

The key must be `~/.config/sops/age/keys.txt` with mode 600 in a directory with
mode 700. Copy it directly between machines, never through a chat or the
clipboard, or restore it from the [key archive](../../docs/key-recovery.md). Its public part must match `user_gws` in `.sops.yaml`:

    nix shell nixpkgs#age -c age-keygen -y ~/.config/sops/age/keys.txt

On a new machine the profile can be activated before the key is restored. The
secrets then stay unavailable, and `make switch` decrypts them once the key is
there. Activation stops when the key is missing although `~/.wakatime.cfg` or
`~/.config/tgsend/.env` exists.

It also stops while one of them is a regular file, because sops-nix would delete
that file. Compare it with the secret first; `cmp -s` prints nothing:

    nix shell nixpkgs#sops -c sops -d --input-type binary --output-type binary \
      secrets/wakatime.cfg | cmp -s - ~/.wakatime.cfg && echo same

Then move the file away and activate the profile.

Git reads `~/.gitconfig` after the managed `~/.config/git/config`, so an old
`~/.gitconfig` keeps overriding it. Move it away after activation. Without it,
`git config --global` fails because the managed file is read-only: change
`home/gws/git.nix` instead.

After a reboot the secrets are missing until the service has run. Lingering is
enabled for `gws`, so this happens at boot, without a login. A user service that
reads a secret needs `Wants=sops-nix.service` and `After=sops-nix.service`. A
cron job has no such ordering and must tolerate a missing file. Git refuses to
commit without the decrypted identity.

## Adding a new host

1. After installing the host:

       ssh-to-age < /etc/ssh/ssh_host_ed25519_key.pub

2. Add the pubkey to `.sops.yaml` as a new anchor and include it in the
   `creation_rules` key group.
3. Re-encrypt any secret files the host needs (`sops updatekeys secrets/foo.yaml`).

The key can also be created before the installation, so that the first boot has
the secrets. The [migration plan of the PC](../../docs/nixos-pc-migration.md) does this.

A host can't decrypt secrets encrypted before its key was added.

## Gotchas

- Flakes only see git-tracked files: `git add` new secret files before rebuilding.
- New hosts must be added to `.sops.yaml` *before* they're given secrets.
