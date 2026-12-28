# IntelliJ IDEA

Custom VM options for IntelliJ IDEA 2026.2. IDEA selects the toolkit from the
session. In native Wayland, `WindowDecorationStyle=server` requests compositor
decorations. `ide.linux.hide.native.title=false` disables the IDEA feature
that hides the native title bar and combines it with the main menu.

On Arch, Home Manager creates a writable options file in `IdeaIC2026.2` when
it is missing. Existing options stay available under **Help → Edit Custom VM
Options**. To apply the two settings to an existing file, add them there and
remove any `-Dawt.toolkit.name=XToolkit` override. Restart IDEA afterwards.

Installations that use `IntelliJIdea2026.2` need the same file in that directory.

See [JetBrains' explanation of window decorations](https://support.jetbrains.com/hc/en-us/articles/40254552079634-Why-window-control-buttons-in-IDE-look-or-placed-differently-from-other-Linux-applications)
and [how IDEA selects Wayland](https://support.jetbrains.com/hc/en-us/articles/40248905603986-Linux-how-to-turn-on-off-native-Wayland-mode).
