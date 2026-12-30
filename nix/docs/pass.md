# Password store

The laptop imports `modules/services/pass.nix` through `home/gws/nixos.nix`.
It enables the GnuPG agent with terminal pinentry and SSH support, and installs
GnuPG, `pass` with the `pass-otp` extension, and the GitHub CLI.

Use `pass otp <entry>` to generate a one-time password for a stored OTP entry.

The private GPG keys are in the encrypted archive that `key-backup` creates. The
[recovery guide](../../docs/key-recovery.md) explains how to create, check and
restore it. The password store itself is a separate private Git repository.

If GPG cannot ask for the password after the import, restart the agent:

```sh
gpgconf --kill gpg-agent
export GPG_TTY=$(tty)
```

In Fish, set the terminal with `set -gx GPG_TTY (tty)` instead of the Bash
`export` command.
Private keys and the password store are not included in this repository.
