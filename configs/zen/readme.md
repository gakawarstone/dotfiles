# Zen Browser

On the Arch PC, Zen comes from [`zen-browser.nix`](../../nix/packages/zen-browser.nix),
which uses the official build. It [updates itself](../../nix/README.md#claude-code-codex-t3-code-and-zen)
in the background for the next start. The version in that file is the fallback.

The package opens the profile with `Default=1` in `~/.zen/profiles.ini`, not the
one recorded for an installation path. That path changes with every update.

Run `make -C configs/zen install` from the repository root to link the custom
UI stylesheet and the preference that enables it into the active Zen profile.
Restart Zen after installing.

`user.js` is applied at every start, so Zen forgets changes to these preferences
made in its settings. Change them in `user.js` instead.

The installer supports native and Flatpak Zen profile locations. It refuses to
replace an existing `userChrome.css` or `user.js` file.

On the Arch PC, Home Manager reads `profiles.ini` during activation and links
the two files from `~/dotfiles/configs/zen` into the default profile. On a fresh
installation, run Zen once, close it, and apply Home Manager again to add the
settings. Existing custom files and ambiguous profile selections are reported
and left for inspection. The rest of Home Manager activation can continue.

When rolling back to a Home Manager generation that still hard-codes the old
profile, move aside the `user.js` and `chrome/userChrome.css` links in that
profile if they point directly to `~/dotfiles/configs/zen`. The old generation
will recreate them through its own `home-files` directory.

## Extensions and search engines

[policies.json](policies.json) installs uBlock Origin, SponsorBlock, Vimium,
Tampermonkey, WakaTime and Jump Cutter from addons.mozilla.org, and adds the
`unduck` and `unduck with perplexity` search engines. Google stays the default.

Zen on Arch reads `/etc/zen/policies/policies.json`. Home Manager writes the
policy to `~/.local/share`, and linking it needs root once:

```sh
sudo ./scripts/install_zen_policy.sh "$HOME/.local/share/zen-dotfiles/policies.json"
```

Restart Zen. Check `about:policies` for errors. To stop using the policy, remove
the link. Installed extensions stay.

- `Extensions.Install` runs once for each version of the list. Extensions can be
  disabled and removed. After the list changes, Zen installs all of it again:
  removed extensions return and disabled ones are turned on. Their settings stay.
- Do not switch to `ExtensionSettings`: even `normal_installed` blocks removal.
- The file in `/etc` replaces the policy from the Nix package, which has only
  `DisableAppUpdate` and `DefaultSerialGuardSetting`. Keep both in the two places.

### Extension settings

Import these files after installing the extensions. An import replaces the
current settings, so export your own first if the profile is already in use.

| Extension | Where | File |
| --- | --- | --- |
| uBlock Origin | Dashboard > Settings > Restore from file | [ublock-origin.json](extensions/ublock-origin.json) |
| SponsorBlock | Options > Backup/Restore > Load from file | [sponsorblock.json](extensions/sponsorblock.json) |
| Vimium | Options > Backup and Restore | [vimium.json](extensions/vimium.json) |

The uBlock Origin import deletes personal filters. Its OnlyHuman list is
imported but not enabled, as on the PC. The SponsorBlock file has only the skip
categories and keeps the existing user ID.

Set up the rest by hand:

- **uBlock Origin filters and Vimium excluded sites** are personal and are not in
  this public repository. Move them with each extension's own export.
- **Tampermonkey**: install [Voice Over Translation](https://github.com/ilyhalight/voice-over-translation/releases/latest/download/vot.user.js)
  and sign in to it again if needed. It is the only script on the PC.
- **WakaTime**: enter the API key, and the API URL if you use your own server. Set
  the logging style to the allow list with only `https://github.com`.
- **Jump Cutter** has no import. Turn on advanced mode, then set sounded speed 1.5,
  silence speed 2.3, margin after 0.13 s and volume threshold 0.005.
- **Add to Feed** is a private extension, so the policy does not install it.
  Install its signed XPI from `about:addons` > Install Add-on From File, then
  enter the login in its options.

Never commit a full export from an extension. It can contain keys, account
details and browsing data.
