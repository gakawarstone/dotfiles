# Zen Browser

Run `make -C configs/zen install` from the repository root to link the custom
UI stylesheet and the preference that enables it into the active Zen profile.
Restart Zen after installing.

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
