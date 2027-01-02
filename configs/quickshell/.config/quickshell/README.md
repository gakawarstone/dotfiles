# HS Flensburg VPN

Click **HSFL** next to Wi-Fi. On NixOS, `nix/modules/system/base.nix`
enables NetworkManager and installs OpenConnect with its NetworkManager plugin.
Apply changes from `~/dotfiles` using `make -C nix switch CONFIGURATION=gklaptop`,
then click **Recheck VPN support** if needed. The helper recognizes the plugin
under `/run/current-system/sw/lib/NetworkManager/VPN`; it does not run pacman
on NixOS. A stopped or inaccessible NetworkManager shows **VPN unavailable**
with the service error and a **Retry** button, separately from missing packages.

On Arch, click **Install VPN support** on first use.
The login terminal installs `openconnect` and
`networkmanager-vpn-plugin-openconnect` using `sudo pacman -S --needed`.
On older Arch installations the plugin package is called
`networkmanager-openconnect`.

Click **Connect** and enter your university username, e.g. `abcd1234`, and
password in the terminal. The student group `HSFL-Studierende` and server
`https://vpn.hs-flensburg.de` are selected automatically. Close the terminal
or press Ctrl+C to cancel a login. Once connected, the terminal closes and
NetworkManager keeps the tunnel running. Click **Disconnect** to stop it.
The lock turns green when NetworkManager reports an active connection.
The helper uses Foot when available, with Kitty as a fallback. If neither is
installed, the panel shows an error. Terminal launch goes through the helper
so a missing executable cannot silently swallow a click.

The helper creates a system-wide `HS Flensburg VPN` NetworkManager profile
with autoconnect disabled. OpenConnect requires an empty
`connection.permissions` list on NetworkManager 1.58. Existing private HSFL
profiles are repaired before login. Passwords are not saved. Session cookies
are passed to NetworkManager through stdin, with secret storage disabled.
OpenConnect uses normal certificate validation during login.

The helper disables DTLS and requests MTU 1280 for new and existing HSFL
profiles. OpenConnect then uses TLS over TCP, avoiding oversized UDP packets
that stalled HTTPS on this network. The gateway may still negotiate a higher
MTU. The NixOS
configuration in `nix/modules/system/base.nix` installs a NetworkManager
`vpn-pre-up` hook to enforce MTU 1280 on this VPN's actual tunnel interface.
Reconnect the VPN after NixOS activation to run the hook.
The Arch PC works without the hook.

The helper routes only the university network through the VPN and restores these
routes on every login. See `nix/docs/hsflensburg.md`.

VPN login requires your university credentials. The connection cannot be
verified without them. NetworkManager manages the VPN routes and DNS.

Sources: [university VPN instructions](https://hs-flensburg.de/studium/service/IT-services/vpn)
and [OpenConnect authentication with NetworkManager](https://www.infradead.org/openconnect/nonroot.html).

# Bar widgets

Right-click the bar to open the widget settings. Drag a widget by its ⠿ handle
or use the arrows to reorder it or move it between the left, center and right
sections. Checkboxes control visibility. **Сбросить порядок** restores the
default positions and keeps the checkboxes unchanged.

Changes apply to every monitor immediately and are saved in `bar-widgets.ini` in
Quickshell's state directory. Shift-right-click resets Pomodoro or stops
LanMouse when used on those widgets.

The `widgets` table in `BarWidgetSettings.qml` defines labels, default order and
visibility. User settings take precedence.

On the PC, called `archlinux` on Arch and `gkpc` on NixOS, notifications come first
in the right section, followed by the iPad screen. Notifications, AI usage, PS5
status, Pomodoro, microphone, Bluetooth and keyboard layout are enabled. Media,
Wi-Fi, volume, LocalSend and HSFL VPN are hidden.

On `gklaptop`, HSFL VPN, Wi-Fi and CPU appear before Bluetooth. Media and battery
appear only when a player or laptop battery is available.

# Cat

A cat walks in the widest free space of the bar and uses the colors of the current
theme. It reacts to the desktop, and the first matching state wins:

- A new notification: it carries a letter to the middle of the free space.
- T3 Code is the active window: it takes turns playing ball and jumping rope with
  the Claude and Codex mascots, batting orbs back to
  [T3boii](https://t3boii-viewer.vercel.app/), who swallows them and dances, and
  watching Claude wake Codex and run from him around the cat.
- Pomodoro is running: it types on a laptop.
- A player is playing: it listens to music.
- Pomodoro is on a break, or there was no input for five minutes: it sleeps.
  Without input it also sleeps when T3 Code is active.
- Otherwise it walks, runs, washes, stretches, rests like a loaf, plays with yarn,
  watches a butterfly, waves, kneads or chases a red dot, in random order.

Poses blend over 320 ms. The two drawings line up at the head as the cat moves
into the new pose.

The cat is hidden when the free space is too narrow. Turn it off with **Кот** in the
bar widget settings. `components/BarCat.js` draws the poses and
`components/BarCat.qml` picks them.

# Launcher

Super+P opens the launcher. The left side lists results and the right side shows
the selected item: its open windows, a file preview and the available keys.

- **Recent** lists the last used applications, except the one in front. The list is
  stored in `launcher-recent.json` in the Quickshell state directory.
- Enter goes to an open window of the application, or starts the application if it
  has none. Ctrl+Enter opens a new window and Ctrl+W closes the window.
- For files, Ctrl+Enter shows the file in Yazi and Ctrl+C copies its path. Text and
  images have a preview.

# PS5 Pro indicator

On the PC, the PlayStation logo is green when the console is on, orange in
Rest Mode and gray when it does not respond. The bar checks the console over
the local network every 15 seconds using Python 3. If the console doesn't reply,
the check retries over Wi-Fi when `ip` finds a direct Wi-Fi route to the console.
Four consecutive failed checks confirm "No reply". A successful reply clears
the failure count immediately. Click the logo to refresh immediately.
Each status change after the first confirmed reading sends a desktop
notification over D-Bus using `gdbus`. The dark notification card uses the
indicator's color for the PlayStation logo, status dot and text.
The default console address is `192.168.178.60`. Set `PS5_PRO_HOST` in the desktop
session to use another address.
Change the default in the `showPs5` entry in `BarWidgetSettings.qml` to display the
indicator on another host.

# iPad screen

Click the tablet icon for a live preview of the IPAD output and a switch that runs
`ipad-screen on` or `ipad-screen off`. The icon is green when the screen is on, gray
when it is off and red after an error or when Sunshine is not running. The widget is
hidden on computers without `ipad-screen`. See
[iPad screen](../../../sunshine-ipad/README.md) for the setup.
The IPAD output has a touch dock instead of the bar.

# Parcel Tracker

Откройте **Parcel Tracker** в лаунчере Quickshell или запустите
`"${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/parcels/launch.sh"`. Нажмите
**Добавить** или Ctrl+N и введите трек-номер. Для номеров DHL Paket вида `JJD`
с 18 цифрами срабатывает автоопределение. Перевозчика также можно выбрать вручную.
Кнопка **На сайте** открывает отслеживание у перевозчика.
Если на сайте номер нужно вводить вручную, приложение копирует его.

Parcel Tracker загружает публичные статусы Hermes и DHL Paket напрямую.
Если DHL не отвечает, откройте отслеживание через **На сайте**.
Для DHL Express и Deutsche Post можно указать ключ **Shipment Tracking – Unified**
через кнопку **DHL API**. Для DPD, GLS, UPS и FedEx отслеживание открывается в
браузере. Приложение проверяет отправления с доступным обновлением при запуске,
по F5 и каждые 30 минут, пока окно открыто.
[Портал DHL API](https://developer.dhl.com/api-reference/shipment-tracking)

Список, история и ключ DHL хранятся в
`${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/parcels/shipments.json`.
Файл доступен только вашему пользователю. Если у старой записи отсутствует
перевозчик, его можно указать кнопкой **Изменить**.

# Dictation

Только на ПК. Откройте **Dictation** в лаунчере и выберите модель, которой
[`dictate`](../../../../packages/dictate) распознаёт речь: Parakeet или TinyASR.
TinyASR не знает немецкого. Выбор действует со следующей записи и хранится в
`${XDG_CONFIG_HOME:-$HOME/.config}/dictate/settings.json`.

Во время диктовки `DictationOverlay.qml` показывает окно внизу активного монитора.
`dictate` передаёт ему состояние через сокет `$XDG_RUNTIME_DIR/dictate-overlay.sock`.
Когда соединение закрывается, окно исчезает, даже если `dictate` упал.
