# IntelliJ IDEA

Custom VM options for IntelliJ IDEA 2026.2. `-Dawt.toolkit.name=XToolkit`
runs IDEA through XWayland. When using native Wayland, the `WindowDecorationStyle`
option lets the compositor handle window decorations. `ide.linux.hide.native.title=false`
disables IDEA's custom Linux title bar so it does not draw its own window controls.
Restart IDEA after changing these options.

Install with `stow -d ~/dotfiles/configs -t ~ idea`, or include `idea` in the
GKdots configuration. When upgrading IDEA, move the VM options file to the new
version's configuration directory and reinstall the link.

See the [JetBrains explanation](https://youtrack.jetbrains.com/articles/SUPPORT-A-639/Why-window-control-buttons-in-IDE-look-or-placed-differently-from-other-Linux-applications).
See also [how to switch between Wayland and XWayland](https://youtrack.jetbrains.com/projects/DCVR/articles/SUPPORT-A-1166/Linux-how-to-turn-on-off-native-Wayland-mode).
