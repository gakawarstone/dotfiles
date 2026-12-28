# HS Flensburg on gklaptop

The VPN setup is maintained in this repository. Nix paths below are relative
to `~/dotfiles/nix`.
`modules/system/base.nix` installs OpenConnect, its NetworkManager plugin,
and the MTU hook. `modules/desktop/quickshell.nix` provides the panel's runtime
commands. The same `~/dotfiles` checkout contains the Quickshell panel,
VPN helper, and its regression tests.

On a fresh installation, restore the repository checkout using
[the dotfiles guide](dotfiles.md), then apply this configuration:

```sh
cd ~/dotfiles
make -C nix switch CONFIGURATION=gklaptop
```

Then connect from the HSFL panel to `vpn.hs-flensburg.de` using the
`HSFL-Studierende` group. The helper creates or repairs the NetworkManager
profile; credentials are entered interactively on each login.

Home Manager provides the Quickshell VPN panel. Its helper must recognize the NixOS plugin path,
`/run/current-system/sw/lib/NetworkManager/VPN/nm-openconnect-service.name`.
`modules/desktop/quickshell.nix` puts Nix-provided `nmcli`, OpenConnect, Python,
and Foot on Quickshell's command path. NixOS dependencies are installed by
rebuilding this configuration; the panel's pacman installer is only for Arch.
If the panel reports **VPN unavailable**, check `systemctl is-active
NetworkManager` and `nmcli general status`, then click **Retry**. Missing VPN
packages and an unavailable service are reported separately.

The VPN gateway negotiates MTU 1390 even when OpenConnect requests 1280.
On this network, GitLab resolves and answers ping but HTTPS stalls at the TLS
handshake with MTU 1390. Setting the tunnel MTU to 1280 restores HTTPS.
`modules/system/base.nix` installs a NetworkManager `vpn-pre-up` hook that
enforces MTU 1280 on this VPN's actual tunnel interface before activation.
It only handles the `HS Flensburg VPN` profile.

The rebuild installs the hook through NixOS's managed `/etc` configuration.
After applying it, reconnect the VPN to run the hook. The same configuration
applies on a fresh installation and after future rebuilds. Verify with
`ip link show tun0` and `curl -I https://gitlab.hs-flensburg.de`; GitLab should
redirect to `/users/sign_in`.

The Arch PC uses the same helper and has no MTU hook. On 27 December 2026 its
tunnel came up with MTU 1303, and HTTPS to GitLab worked through it. If HTTPS
stalls there later, check the MTU with `ip link show vpn0`.

On both machines the helper sends only the university network, `193.175.176.0/20`,
through the tunnel. This includes GitLab. Other traffic stays on the normal
connection, as do university services hosted elsewhere, such as Moodle. The
helper sets these routes on every login, replacing manual changes to
`ipv4.routes`.

With `systemd-resolved`, only `hs-flensburg.de` and the domains announced by the
gateway use the university's DNS servers. NixOS enables it in
`modules/system/base.nix`. On Arch, run `make bootstrap INSTALLERS=split-dns`
once. Without it, all DNS queries go to the university while the VPN is
connected. Check the result with `resolvectl status vpn0`.

`home/gws/secrets.nix` installs the Git identities and GitLab HTTPS credential.
`home/gws/git.nix` configures the credential helper through Home Manager. The
laptop separately imports `modules/services/eduroam.nix` for Wi-Fi. The identities,
GitLab token, and eduroam profile
come from encrypted files in `secrets/` during NixOS activation. The Git
credential helper uses the token automatically for Git over HTTPS.

The encrypted `secrets/git-default-identity.cfg` becomes `~/.gitconfig` and
includes the encrypted HS Flensburg identity for repositories whose remote
points at `gitlab.hs-flensburg.de`. For HTTPS access, the credential helper
reads the decrypted `secrets/gitlab-hs-flensburg.json` from `/run/secrets/`.
On the Arch PC, `home/gws/arch-secrets.nix` includes both identities from
`~/.config/sops-nix/secrets/` instead, and `~/.gitconfig` must not exist.
Only `gws` can read these files; their contents are never embedded in the Nix
store. Git commits still record the selected author name and email.

To rotate the GitLab token, edit the encrypted file and rebuild:

```sh
cd ~/dotfiles/nix
nix shell nixpkgs#sops -c sops secrets/gitlab-hs-flensburg.json
cd ..
make -C nix switch CONFIGURATION=gklaptop
```

On the Arch PC, activate the `gws@arch` Home Manager profile instead.

The JSON file contains `username` and `token` fields. For GitLab personal
access tokens, `username` is `oauth2`. See [eduroam](eduroam.md) for Wi-Fi
credential updates and connection checks.

## Merge requests in T3 Code

Home Manager installs `glab` for T3 Code. While connected to the HS Flensburg
VPN, import the existing SOPS token into the desktop keyring once per user
profile and after rotating the token:

```sh
nix shell nixpkgs#jq -c jq -er '.token' /run/secrets/hsflensburg-gitlab |
  glab auth login --hostname gitlab.hs-flensburg.de --git-protocol https --use-keyring --stdin
```

On the Arch PC, read `~/.config/sops-nix/secrets/hsflensburg-gitlab` instead.
