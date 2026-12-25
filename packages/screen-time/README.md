# Screen Time

A Quickshell window for time spent in the focused app, with an activity chart and a breakdown by app. Open the launcher with Win+Space and choose **Screen Time**.

On gklaptop, ActivityWatch starts with the systemd user manager. The [`awatcher` service](../../nix/home/gws/services/activitywatch.nix) records focused apps and idle status. Screen Time reads that history through the local API and counts only time marked active.

The report comes from the Blood program in this directory. `screen-time.py` computes the same numbers and is used where `screen-time` is not in `PATH`. Rebuild the home configuration after changing a `.blood` file.

## Empty Week on gklaptop

The plain **Hyprland** entry in tuigreet runs `start-hyprland` directly and leaves `graphical-session.target` inactive. A watcher enabled only for that target can stay stopped while `activitywatch.service` continues serving older events. When those events are outside the selected week, the Python report succeeds with zero seconds and no apps, which Quickshell displays as `0m` and `No app history yet`.

Plain Hyprland now imports the current Wayland environment and starts the enabled watcher from its startup hook. In **Hyprland (uwsm-managed)**, systemd starts the watcher through `graphical-session.target`.

To apply the startup command in an already running plain Hyprland session, run this from a terminal in that session:

```sh
systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE
systemctl --user restart awatcher.service
```

After a fresh Hyprland login, verify that both services started automatically:

```sh
systemctl --user is-active activitywatch.service awatcher.service
```

Use a focused app for about a minute, then check the API and the summary:

```sh
for kind in window afk; do
  curl -fsS "http://127.0.0.1:5600/api/0/buckets/aw-watcher-${kind}_gklaptop/events?limit=1"
  printf '\n'
done
screen-time week
```

The window event should be recent and the AFK event should be a `not-afk` entry from the current session if you have stayed active. The summary should return `status: ok`, positive `total_seconds`, a populated `apps` list, and a day with activity. Open **Screen Time → Week** to check the same total (rounded to minutes), chart, and app list. The window refreshes every 30 seconds while open.

The ActivityWatch dashboard is available at <http://127.0.0.1:5600>. Screen Time supports day, week, month, and year views and reads the same history. Activity during a gap in collection cannot be recovered.

The collector records window titles as well as app names in ActivityWatch, although this window only displays app names. ActivityWatch keeps the data locally in your user account.
