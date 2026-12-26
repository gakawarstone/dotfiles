import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "."
import "./components"

Scope {
    id: root

    property bool open: false
    property int selectedIndex: 0
    property string activeMenu: "root"
    property var navigationStack: []
    property var fileItems: []
    property string fileSearchQuery: ""
    // Application ids, last used first. The first recentLimit of them that are
    // not in front when the launcher opens are listed on the first page.
    property var usedApplications: []
    property var recentApplications: []
    readonly property int recentLimit: 4
    readonly property int rowHeight: 46
    readonly property int sectionHeight: 32
    readonly property string query: searchField.text.trim()
    readonly property var searchVariants: queryVariants(query)
    readonly property string editableConfigRoot: Quickshell.env("HOME") + "/dotfiles/configs"
    readonly property string hyprlandConfig: editableConfigRoot + "/hyprland/.config/hypr/hyprland.lua"
    readonly property string quickshellConfig: editableConfigRoot + "/quickshell/.config/quickshell/shell.qml"

    // Mapping from the Russian keyboard layout to the US layout, so that
    // typing "кув" (what "red" produces on a Russian keyboard) also matches "red".
    readonly property var cyrToLat: {
        "й":"q","ц":"w","у":"e","к":"r","е":"t","н":"y","г":"u","ш":"i","щ":"o","з":"p","х":"[","ъ":"]",
        "ф":"a","ы":"s","в":"d","а":"f","п":"g","р":"h","о":"j","л":"k","д":"l","ж":";","э":"'",
        "я":"z","ч":"x","с":"c","м":"v","и":"b","т":"n","ь":"m","б":",","ю":".","/":"/"
    }

    function latToCyr() {
        const m = {}
        for (const k in cyrToLat) {
            const v = cyrToLat[k]
            if (v && v.length === 1) m[v] = k
        }
        return m
    }

    function transliterate(text, dir) {
        const map = dir === "lat" ? latToCyr() : cyrToLat
        let out = ""
        for (const ch of text.toLowerCase())
            out += map[ch] !== undefined ? map[ch] : ch
        return out
    }

    function queryVariants(query) {
        const q = query.toLowerCase()
        const variants = [q]
        const toLat = transliterate(q, "cyr")
        if (toLat !== q) variants.push(toLat)
        const toCyr = transliterate(q, "lat")
        if (toCyr !== q) variants.push(toCyr)
        return variants
    }

    readonly property var menuItems: [
        { id: "apps", parent: "root", kind: "menu", icon: "󰀻", label: "Apps", description: "Installed applications" },
        { id: "actions", parent: "root", kind: "menu", icon: "󱓞", label: "Actions", description: "Common desktop actions" },
        { id: "setup", parent: "root", kind: "menu", icon: "", label: "Setup", description: "Edit desktop configuration" },
        { id: "system", parent: "root", kind: "menu", icon: "", label: "System", description: "Lock, suspend, or log out" },
        { id: "kaufland", parent: "root", kind: "action", icon: "", label: "Kaufland Flensburg", description: "Weekly offers", command: 'exec "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/kaufland/launch.sh"' },
        { id: "parcels", parent: "root", kind: "action", icon: "󰏗", label: "Parcel Tracker", description: "DHL, Hermes, DPD, GLS, UPS, FedEx", command: 'exec "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/parcels/launch.sh"' },
        { id: "energy", parent: "root", kind: "action", icon: "", label: "Energy Meter", description: "Power use and electricity cost", command: "qs ipc call energy-meter toggle" },
        { id: "screen-time", parent: "root", kind: "action", icon: "󰥔", label: "Screen Time", description: "Time spent in apps", command: "qs ipc call screen-time toggle" },

        { id: "actions.terminal", parent: "actions", kind: "action", icon: "", label: "Terminal", description: "Open Foot", command: "foot" },
        { id: "actions.files", parent: "actions", kind: "action", icon: "", label: "Files", description: "Open Dolphin", command: "dolphin" },
        { id: "actions.activity", parent: "actions", kind: "action", icon: "󰄨", label: "Activity", description: "Open btop", command: "foot -e btop" },
        { id: "actions.screenshot", parent: "actions", kind: "action", icon: "", label: "Screenshot", description: "Drag an area or click a monitor", command: "screen area" },
        { id: "actions.notifications", parent: "actions", kind: "action", icon: "󰂚", label: "Notifications", description: "Toggle notification center", command: "qs ipc call notifications toggle" },
        { id: "actions.theme", parent: "actions", kind: "action", icon: "󰸌", label: "Toggle theme", description: "Switch between Latte and Mocha", command: "toggle_theme" },

        { id: "setup.hyprland", parent: "setup", kind: "action", icon: "", label: "Hyprland", description: "Edit hyprland.lua", command: ["foot", "-e", "nvim", hyprlandConfig] },
        { id: "setup.quickshell", parent: "setup", kind: "action", icon: "󰖯", label: "Quickshell", description: "Edit the shell configuration", command: ["foot", "-e", "nvim", quickshellConfig] },

        { id: "system.lock", parent: "system", kind: "action", icon: "", label: "Lock", description: "Lock the session", command: "lock" },
        { id: "system.suspend", parent: "system", kind: "action", icon: "󰒲", label: "Suspend", description: "Suspend the computer", command: "systemctl suspend" },
        { id: "system.logout", parent: "system", kind: "action", icon: "󰍃", label: "Log out", description: "Exit Hyprland", command: "hyprctl dispatch exit" }
    ]

    readonly property var applicationItems: DesktopEntries.applications.values
        .filter(app => !app.noDisplay)
        .map(app => ({
            id: "apps." + app.id,
            parent: "apps",
            kind: "app",
            icon: app.icon,
            label: app.name,
            description: "Application",
            subtitle: [app.genericName, app.comment].map(text => text.trim())
                .find(text => text && text.toLowerCase() !== app.name.toLowerCase()),
            application: app
        }))

    readonly property var allItems: menuItems.concat(applicationItems, fileItems)
    readonly property var displayItems: {
        if (!query) {
            const items = allItems.filter(item => item.parent === activeMenu)
            if (activeMenu === "apps")
                return items.sort((left, right) => left.label.localeCompare(right.label))
            if (activeMenu !== "root")
                return items
            return recentApplications.map(id => applicationItems.find(item => item.application.id === id))
                .filter(item => item)
                .map(item => Object.assign({}, item, { section: "Recent" }))
                .concat(items.map(item => Object.assign({}, item, { section: "Menu" })))
        }

        // Name prefixes come first, then other name matches, then descriptions and paths.
        const rankFor = item => {
            const label = item.label.toLowerCase()
            const labels = [label, transliterate(label, "cyr")]
            if (searchVariants.some(v => labels.some(text => text.startsWith(v))))
                return 0
            if (searchVariants.some(v => labels.some(text => text.includes(v))))
                return 1
            const hay = [item.description, item.subtitle, pathFor(item)].join(" ").toLowerCase()
            const hayTranslit = transliterate(hay, "cyr")
            return searchVariants.some(v => hay.includes(v) || hayTranslit.includes(v)) ? 2 : -1
        }
        // Equal names, such as two Telegram entries, start with the last used one.
        const usedOrder = item => {
            const index = item.kind === "app" ? usedApplications.indexOf(item.application.id) : -1
            return index < 0 ? usedApplications.length : index
        }
        const sections = { app: "Apps", file: "Files" }
        const matches = allItems.filter(item => isDescendantOf(item, activeMenu))
            .map(item => Object.assign({}, item, { rank: rankFor(item), section: sections[item.kind] ?? "Actions" }))
            .filter(item => item.rank >= 0)
            .sort((left, right) => left.rank - right.rank || usedOrder(left) - usedOrder(right)
                || left.label.localeCompare(right.label))

        // The section with the best match goes first. Files always go last.
        const best = section => matches.find(item => item.section === section)?.rank ?? 3
        const order = best("Actions") < best("Apps") ? ["Actions", "Apps", "Files"] : ["Apps", "Actions", "Files"]
        return [].concat(...order.map(section => matches.filter(item => item.section === section)))
    }
    readonly property var selectedItem: displayItems[selectedIndex] ?? null
    readonly property var selectedWindows: windowsFor(selectedItem)
    readonly property var selectedActions: actionsFor(selectedItem)

    // Application id → open windows, the last focused window first.
    readonly property var openWindows: {
        const result = {}
        if (!open)
            return result
        for (const toplevel of Hyprland.toplevels.values) {
            const id = applicationIdFor(toplevel)
            if (!id)
                continue
            result[id] = (result[id] ?? []).concat([{
                toplevel: toplevel,
                title: toplevel.title,
                workspace: (toplevel.workspace?.name ?? "").replace(/^special:/, ""),
                focusOrder: focusOrder(toplevel)
            }])
        }
        for (const id in result) {
            result[id].sort((left, right) => left.focusOrder - right.focusOrder)
            // Go to another window when this application is already in front.
            if (result[id].length > 1 && result[id][0].toplevel === currentToplevel())
                result[id].push(result[id].shift())
        }
        return result
    }

    readonly property var activeScreen: {
        const monitor = Hyprland.focusedMonitor
        for (let i = 0; monitor && i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i].name === monitor.name)
                return Quickshell.screens[i]
        }
        return Quickshell.screens[0] ?? null
    }

    function itemById(id) {
        return menuItems.find(item => item.id === id)
    }

    function isDescendantOf(item, ancestorId) {
        if (ancestorId === "root")
            return true

        let current = item
        while (current && current.parent !== "root") {
            if (current.parent === ancestorId)
                return true
            current = itemById(current.parent)
        }
        return false
    }

    function pathFor(item) {
        const labels = []
        let current = itemById(item.parent)
        while (current) {
            labels.unshift(current.label)
            current = itemById(current.parent)
        }
        return labels.join(" › ")
    }

    function descriptionFor(item) {
        if (!item)
            return ""
        if (item.kind === "file")
            return item.path.slice(0, item.path.lastIndexOf("/")).replace(Quickshell.env("HOME"), "~")
        return item.subtitle ?? item.description
    }

    function noteFor(item) {
        if (item.kind === "menu")
            return "›"
        if (item.kind === "app") {
            const names = windowsFor(item).map(window => window.workspace).filter(name => name)
            return names.length ? "ws " + [...new Set(names)].sort().join(", ") : ""
        }
        return query && item.kind === "action" ? pathFor(item) : ""
    }

    function windowsFor(item) {
        return item?.kind === "app" ? openWindows[item.application.id] ?? [] : []
    }

    // The window class is usually the desktop file id or its StartupWMClass.
    // T3 Code only shares the last part: t3code and com.t3tools.T3Code.
    function applicationIdFor(toplevel) {
        const windowClass = (toplevel?.wayland?.appId || toplevel?.lastIpcObject?.class || "").toLowerCase()
        if (!windowClass)
            return ""
        const applications = applicationItems.map(item => item.application)
        const lastPart = text => text.toLowerCase().split(".").pop()
        const match = applications.find(app => app.id.toLowerCase() === windowClass)
            ?? applications.find(app => app.startupClass.toLowerCase() === windowClass)
            ?? applications.find(app => lastPart(app.id) === lastPart(windowClass))
        return match?.id ?? ""
    }

    function focusOrder(toplevel) {
        return toplevel.lastIpcObject?.focusHistoryID ?? 999
    }

    // Hyprland keeps the last active window on an empty workspace.
    function currentToplevel() {
        const toplevel = Hyprland.activeToplevel
        return toplevel && toplevel.workspace === Hyprland.focusedWorkspace ? toplevel : null
    }

    function rememberApplication(id) {
        if (id && id !== usedApplications[0])
            usedApplications = [id].concat(usedApplications.filter(other => other !== id)).slice(0, 20)
    }

    function actionsFor(item) {
        if (!item)
            return []
        if (item.kind === "menu")
            return [{ label: "Open menu", shortcut: "↵", run: () => enterMenu(item.id) }]
        if (item.kind === "file")
            return [
                { label: "Open", shortcut: "↵", run: () => {
                    Qt.openUrlExternally("file://" + item.path.split("/").map(encodeURIComponent).join("/"))
                    hide()
                } },
                { label: "Show in Yazi", shortcut: "Ctrl ↵", run: () => {
                    Quickshell.execDetached(["foot", "-e", "yazi", item.path])
                    hide()
                } },
                { label: "Copy path", shortcut: "Ctrl C", run: () => {
                    Quickshell.clipboardText = item.path
                    hide()
                } }
            ]
        if (item.kind === "action")
            return [{ label: "Run", shortcut: "↵", run: () => {
                actionProcess.command = Array.isArray(item.command) ? item.command : ["sh", "-lc", item.command]
                actionProcess.running = true
                hide()
            } }]

        const window = windowsFor(item)[0]
        if (!window)
            return [{ label: "Launch", shortcut: "↵", run: () => launch(item.application) }]
        return [
            { label: "Go to window", shortcut: "↵", run: () => goToWindow(window) },
            { label: "New window", shortcut: "Ctrl ↵", run: () => launch(item.application) },
            { label: "Close window", shortcut: "Ctrl W", run: () => window.toplevel.wayland?.close() }
        ]
    }

    function launch(application) {
        const newWindow = openWindows[application.id]
            ? application.actions.find(action => /^new-?window$/i.test(action.id)) : null
        rememberApplication(application.id)
        ;(newWindow ?? application).execute()
        hide()
    }

    function goToWindow(window) {
        hide()
        window.toplevel.wayland?.activate()
    }

    function runAction(shortcut) {
        const action = selectedActions.find(action => action.shortcut === shortcut)
        action?.run()
        return action !== undefined
    }

    function labelFor(label) {
        const escape = text => text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
        if (!query)
            return escape(label)
        const lowerLabel = label.toLowerCase()
        const match = searchVariants.find(variant => lowerLabel.includes(variant))
        if (!match)
            return escape(label)
        const start = lowerLabel.indexOf(match)
        const end = start + match.length
        return escape(label.slice(0, start)) + '<font color="' + Theme.mauve + '"><u>'
            + escape(label.slice(start, end)) + "</u></font>" + escape(label.slice(end))
    }

    function searchFiles() {
        const query = searchField.text.trim()
        if (!open || activeMenu !== "root" || query.length < 2 || query.startsWith("?")) {
            fileSearchQuery = ""
            fileItems = []
            fileSearchProcess.running = false
            return
        }

        if (fileSearchProcess.running) {
            fileSearchProcess.running = false
            return
        }

        fileSearchQuery = query
        fileSearchProcess.command = ["fd", "--type", "file", "--absolute-path", "-i",
                                     "--fixed-strings", "--print0", "--max-results", "100",
                                     "--exclude", ".git", "--exclude", ".cache", "--exclude", "node_modules",
                                     query, Quickshell.env("HOME")]
        fileSearchProcess.running = true
    }

    function menuTitle() {
        const item = itemById(activeMenu)
        return item ? item.label : "Go"
    }

    function show() {
        searchField.text = ""
        activeMenu = "root"
        navigationStack = []
        const current = applicationIdFor(currentToplevel())
        // Open applications fill the list until the history is long enough.
        const openApplications = [...Hyprland.toplevels.values]
            .sort((left, right) => focusOrder(left) - focusOrder(right))
            .map(applicationIdFor)
        recentApplications = [...new Set(usedApplications.concat(openApplications))].filter(id => id !== current
            && applicationItems.some(item => item.application.id === id)).slice(0, recentLimit)
        selectedIndex = 0
        results.lastMouse = Qt.point(-1, -1)
        // Load the workspaces and focus order of windows that changed since the last time.
        Hyprland.refreshToplevels()
        usedFile.setText(JSON.stringify(usedApplications))
        open = true
        Qt.callLater(() => searchField.forceActiveFocus())
    }

    function hide() {
        open = false
    }

    function moveSelection(offset) {
        if (displayItems.length === 0)
            return
        selectedIndex = (selectedIndex + offset + displayItems.length) % displayItems.length
        showSelection()
    }

    function showSelection() {
        // Row 0 also shows its section title.
        if (selectedIndex === 0)
            results.positionViewAtBeginning()
        else
            results.positionViewAtIndex(selectedIndex, ListView.Contain)
    }

    function enterMenu(id) {
        navigationStack = navigationStack.concat([activeMenu])
        activeMenu = id
        searchField.text = ""
        selectedIndex = 0
    }

    function goBack() {
        if (searchField.text.length > 0) {
            searchField.text = ""
            return
        }
        if (navigationStack.length === 0) {
            hide()
            return
        }

        activeMenu = navigationStack[navigationStack.length - 1]
        navigationStack = navigationStack.slice(0, -1)
        selectedIndex = 0
    }

    // Files arrive after the other results and go last, so the selection stays valid.
    onDisplayItemsChanged: {
        selectedIndex = Math.max(0, Math.min(selectedIndex, displayItems.length - 1))
        Qt.callLater(showSelection)
    }

    Connections {
        target: Hyprland

        function onActiveToplevelChanged() {
            root.rememberApplication(root.applicationIdFor(Hyprland.activeToplevel))
        }
    }

    FileView {
        id: usedFile
        path: Quickshell.statePath("launcher-recent.json")
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onSaveFailed: error => console.warn("Could not save recent applications:", error)
    }

    Component.onCompleted: {
        try {
            usedApplications = JSON.parse(usedFile.text() || "[]")
        } catch (error) {
            console.warn("Could not read recent applications:", error)
        }
    }

    Process {
        id: actionProcess
    }

    Timer {
        id: fileSearchTimer
        interval: 180
        onTriggered: root.searchFiles()
    }

    Process {
        id: fileSearchProcess
        stdout: StdioCollector { id: fileSearchOutput }
        onExited: {
            const query = searchField.text.trim()
            if (root.open && root.activeMenu === "root" && query === root.fileSearchQuery) {
                root.fileItems = fileSearchOutput.text.split("\0").filter(path => path.length > 0).map(path => ({
                    id: "file." + path,
                    parent: "root",
                    kind: "file",
                    icon: "󰈔",
                    label: path.slice(path.lastIndexOf("/") + 1),
                    path: path
                }))
            }
            if (root.open && query !== root.fileSearchQuery)
                fileSearchTimer.restart()
        }
    }

    IpcHandler {
        target: "launcher"

        function toggle() {
            root.open ? root.hide() : root.show()
        }

        function close() {
            root.hide()
        }
    }

    PanelWindow {
        screen: root.activeScreen
        visible: root.open
        color: "transparent"
        exclusiveZone: 0

        WlrLayershell.layer: WlrLayershell.Overlay
        WlrLayershell.namespace: "quickshell-launcher"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.5)

            MouseArea {
                anchors.fill: parent
                onClicked: root.hide()
            }
        }

        Rectangle {
            id: launcherPanel

            readonly property int listInset: 10
            readonly property bool showDetails: width >= 700
            readonly property color selectionFill: Qt.tint(Theme.base, Qt.rgba(Theme.mauve.r, Theme.mauve.g, Theme.mauve.b, 0.16))

            anchors.centerIn: parent
            width: Math.min(940, Math.max(0, parent.width - 32))
            // Two section titles, the recent applications and the main menu fit without scrolling.
            height: Math.min(parent.height - 32, header.Layout.preferredHeight + 3 + 2 * listInset
                + 2 * root.sectionHeight + (root.recentLimit + root.menuItems.filter(item => item.parent === "root").length) * root.rowHeight)
            color: Theme.base
            border.color: Theme.surface1
            radius: 22

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 1
                spacing: 0

                RowLayout {
                    id: header
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.leftMargin: 20
                    Layout.rightMargin: 20
                    Layout.preferredHeight: 72
                    spacing: 14

                    LauncherKeycap {
                        id: backButton
                        visible: root.activeMenu !== "root"
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        text: "←"
                        Accessible.role: Accessible.Button
                        Accessible.name: "Back"
                        Accessible.onPressAction: root.goBack()

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.goBack()
                        }
                    }

                    Text {
                        visible: !backButton.visible
                        text: ""
                        color: Theme.mauve
                        font.family: "MonaspiceKr Nerd Font"
                        font.pixelSize: 23
                        Accessible.ignored: true
                    }

                    TextInput {
                        id: searchField
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: Theme.text
                        selectionColor: Theme.mauve
                        selectedTextColor: Theme.base
                        clip: true
                        font.pixelSize: 23
                        verticalAlignment: TextInput.AlignVCenter
                        Accessible.name: placeholder.text
                        onTextChanged: {
                            root.selectedIndex = 0
                            root.fileItems = []
                            fileSearchTimer.restart()
                        }

                        Text {
                            id: placeholder
                            anchors.fill: parent
                            visible: searchField.text.length === 0
                            text: root.activeMenu === "root" ? "Search apps and files…" : "Search " + root.menuTitle().toLowerCase() + "…"
                            color: Theme.subtext0
                            font: searchField.font
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                        }

                        Keys.onEscapePressed: root.goBack()
                        Keys.onUpPressed: root.moveSelection(-1)
                        Keys.onDownPressed: root.moveSelection(1)
                        Keys.onReturnPressed: event => root.runAction(event.modifiers & Qt.ControlModifier ? "Ctrl ↵" : "↵")
                        Keys.onEnterPressed: event => root.runAction(event.modifiers & Qt.ControlModifier ? "Ctrl ↵" : "↵")
                        Keys.onPressed: event => {
                            if (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_W) {
                                event.accepted = root.runAction("Ctrl W")
                            } else if (event.matches(StandardKey.Copy) && searchField.selectedText.length === 0) {
                                event.accepted = root.runAction("Ctrl C")
                            } else if ((event.key === Qt.Key_Backspace || event.key === Qt.Key_Left) && searchField.text.length === 0) {
                                root.goBack()
                                event.accepted = true
                            } else if (event.key === Qt.Key_Right && searchField.text.length === 0) {
                                root.runAction("↵")
                                event.accepted = true
                            }
                        }
                    }

                    LauncherKeycap { text: "Esc" }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.surface1
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    ListView {
                        id: results
                        property point lastMouse: Qt.point(-1, -1)

                        Layout.fillWidth: !launcherPanel.showDetails
                        Layout.fillHeight: true
                        Layout.preferredWidth: launcherPanel.width * 0.45
                        Layout.margins: launcherPanel.listInset
                        model: root.displayItems
                        clip: true
                        currentIndex: root.selectedIndex

                        delegate: Item {
                            id: result
                            required property var modelData
                            required property int index
                            readonly property bool selected: index === root.selectedIndex
                            readonly property string sectionTitle: modelData.section
                                && modelData.section !== root.displayItems[index - 1]?.section ? modelData.section : ""

                            width: results.width
                            height: root.rowHeight + (sectionTitle ? root.sectionHeight : 0)

                            Text {
                                x: 12
                                height: root.sectionHeight
                                visible: result.sectionTitle.length > 0
                                text: result.sectionTitle
                                color: Theme.subtext0
                                font.pixelSize: 15
                                verticalAlignment: Text.AlignVCenter
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: root.rowHeight
                                color: result.selected ? launcherPanel.selectionFill : "transparent"
                                radius: 11

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 14
                                    spacing: 14

                                    LauncherIcon {
                                        item: result.modelData
                                        size: 30
                                        Layout.preferredWidth: size
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: root.labelFor(result.modelData.label)
                                        textFormat: Text.StyledText
                                        color: Theme.text
                                        elide: Text.ElideRight
                                        font.pixelSize: 18
                                    }

                                    Text {
                                        text: root.noteFor(result.modelData)
                                        color: Theme.subtext0
                                        font.pixelSize: 15
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    // Rows also move under a still pointer when the launcher opens or
                                    // the list scrolls. Only a moved pointer changes the selection.
                                    onPositionChanged: mouse => {
                                        const position = mapToItem(null, mouse.x, mouse.y)
                                        const moved = results.lastMouse.x >= 0 && (results.lastMouse.x !== position.x || results.lastMouse.y !== position.y)
                                        results.lastMouse = position
                                        if (moved)
                                            root.selectedIndex = result.index
                                    }
                                    onClicked: {
                                        root.selectedIndex = result.index
                                        root.runAction("↵")
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.displayItems.length === 0
                            text: "No matches"
                            color: Theme.subtext0
                            font.pixelSize: 19
                        }
                    }

                    Rectangle {
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1
                        visible: launcherPanel.showDetails
                        color: Theme.surface1
                    }

                    LauncherDetails {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: launcherPanel.showDetails
                        bottomRightRadius: launcherPanel.radius - 1
                        item: root.selectedItem
                        description: root.descriptionFor(root.selectedItem)
                        windows: root.selectedWindows
                        actions: root.selectedActions
                        onWindowActivated: window => root.goToWindow(window)
                    }
                }
            }
        }
    }
}
