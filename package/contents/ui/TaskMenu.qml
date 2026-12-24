pragma ComponentBehavior: Bound

import QtQuick
import QtQml.Models

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.workspace.dbus as DBus

import "AppUnit.js" as AppUnit

// Created for one right-click and destroyed when it closes, with its models.
PlasmaExtras.Menu {
    id: menu

    required property var task
    property bool forceQuit: false
    readonly property var tasksModel: task.dock.tasksModel
    readonly property string appId: (task.model.AppId ?? "").replace(/\.desktop$/, "")
    readonly property int maximumPerSection: 10

    // The systemd unit of this app, once it is known to be this app's alone.
    property string unit: ""
    property bool frozen: false
    property bool opened: false

    property Loader shortcuts: Loader {
        active: Plasmoid.configuration.menuShortcuts && menu.appId !== ""
        sourceComponent: Item {
            readonly property alias favorites: favorites
            readonly property var actions: actionReader.object?.model.actionList ?? []
            readonly property alias places: placeReader

            Kicker.SimpleFavoritesModel {
                id: favorites
                favorites: [menu.appId + ".desktop"]
            }

            Instantiator {
                id: actionReader
                model: favorites
                delegate: QtObject { required property var model }
            }

            Instantiator {
                id: placeReader
                model: ["org.kde.dolphin", "org.gnome.Nautilus"].includes(menu.appId) ? placesComponent.createObject(menu.shortcuts) : null
                delegate: QtObject { required property var model }
            }
        }
    }

    property Component placesComponent: Component {
        Kicker.ComputerModel {}
    }

    property Component itemComponent: Component {
        PlasmaExtras.MenuItem {}
    }

    property Timer fallback: Timer {
        interval: 200
        onTriggered: menu.show()
    }

    visualParent: task
    placement: task.dock.menuPlacement
    onStatusChanged: if (status === PlasmaExtras.Menu.Closed) menu.destroy()

    function systemd(iface: string, path: string, member: string, args: var, signature: string, done: var, failed: var): void {
        DBus.SessionBus.asyncCall({
            service: "org.freedesktop.systemd1",
            path: path,
            iface: iface,
            member: member,
            arguments: args,
            signature: signature,
        }, done, failed);
    }

    function callManager(member: string, args: var, signature: string, done: var, failed: var): void {
        systemd("org.freedesktop.systemd1.Manager", "/org/freedesktop/systemd1", member, args, signature, done, failed);
    }

    function changeUnit(member: string, args: var, signature: string): void {
        callManager(member, args, signature, () => {}, error => console.warn("Horizon Dock:", member, error.message));
    }

    // Asks systemd which unit the app runs in before opening, as an open menu cannot grow.
    // The menu may be shown by the timer, or closed and destroyed, before the answers arrive.
    function prepare(): void {
        const pid = task.running ? task.model.AppPid : 0;
        if (!(pid > 0)) {
            show();
            return;
        }
        fallback.start();
        const giveUp = () => menu?.show();
        callManager("GetUnitByPID", [new DBus.uint32(pid)], "(u)", reply => {
            const path = String(reply.value.value ?? reply.value);
            const name = AppUnit.nameFromPath(path);
            if (!menu || menu.opened || !AppUnit.belongsTo(name, menu.appId)) {
                giveUp();
                return;
            }
            systemd("org.freedesktop.DBus.Properties", path, "Get",
                [new DBus.string("org.freedesktop.systemd1.Unit"), new DBus.string("FreezerState")], "(ss)", state => {
                    if (menu && !menu.opened) {
                        menu.frozen = String(state.value.value ?? state.value) === "frozen";
                        menu.unit = name;
                        menu.show();
                    }
                }, giveUp);
        }, giveUp);
    }

    function show(): void {
        if (!opened) {
            opened = true;
            fallback.stop();
            fillShortcuts();
            openRelative();
        }
    }

    function add(before: var, text: string, icon: var, clicked: var): void {
        const item = itemComponent.createObject(menu, {text: text, icon: icon});
        item.clicked.connect(clicked);
        addMenuItem(item, before);
    }

    function addHeader(before: var, text: string): void {
        addMenuItem(itemComponent.createObject(menu, {text: text, section: true}), before);
    }

    function fillShortcuts(): void {
        const source = shortcuts.item;
        if (!source) {
            return;
        }
        const jumps = [];
        const recent = [];
        for (const action of Array.from(source.actions)) {
            if (action.actionId === "_kicker_jumpListAction" && !(task.running && action.icon === "window-new")) {
                jumps.push(action);
            } else if (action.actionId === "_kicker_recentDocument" || action.actionId === "_kicker_forgetRecentDocuments") {
                recent.push(action);
            }
        }
        const run = action => () => source.favorites.trigger(0, action.actionId, action.actionArgument);

        const places = [];
        for (let i = 0; i < source.places.count; ++i) {
            const place = source.places.objectAt(i).model;
            if (/^(file|trash|remote):(?!.*\.desktop$)/.test(place.url?.toString() ?? "")) {
                places.push(place);
            }
        }
        if (places.length > 0) {
            addHeader(newWindow, i18ndc("plasma_applet_org.kde.plasma.taskmanager", "@title:group for section of menu items", "Places"));
            for (const place of places.slice(0, maximumPerSection)) {
                const url = place.url;
                add(newWindow, place.display, place.decoration, () => menu.tasksModel.requestOpenUrls(menu.task.modelIndex(), [url]));
            }
        }
        if (recent.length > 0) {
            addHeader(newWindow, i18ndc("plasma_applet_org.kde.plasma.taskmanager", "@title:group for section of menu items", "Recent Files"));
            for (const action of recent.slice(0, maximumPerSection)) {
                add(newWindow, action.text, action.icon ?? "", run(action));
            }
        }
        if (places.length + recent.length > 0) {
            addMenuItem(itemComponent.createObject(menu, {separator: true}), newWindow);
        }
        for (const action of jumps.slice(0, maximumPerSection)) {
            add(afterActions, action.text, action.icon ?? "", run(action));
        }
    }

    PlasmaExtras.MenuItem {
        visible: menu.task.hasPlayer
        text: menu.task.keepExpanded ? i18n("Auto-hide Widget") : i18n("Keep Widget Expanded")
        icon: menu.task.keepExpanded ? "view-restore" : "view-fullscreen"
        onClicked: menu.task.dock.toggleInList("expandedPlayers", menu.task.launcherKey)
    }

    PlasmaExtras.MenuItem {
        id: newWindow
        text: menu.task.running ? i18ndc("plasma_applet_org.kde.plasma.taskmanager", "action:inmenu", "Open New Window") : i18nd("kio6", "Open")
        icon: menu.task.running ? "window-new" : "system-run"
        onClicked: menu.tasksModel.requestNewInstance(menu.task.modelIndex())
    }

    PlasmaExtras.MenuItem {
        id: afterActions
        separator: true
    }

    PlasmaExtras.MenuItem {
        visible: !menu.task.model.IsStartup
        text: menu.task.model.HasLauncher ? i18n("Remove from Dock") : i18n("Keep in Dock")
        icon: menu.task.model.HasLauncher ? "list-remove" : "starred"
        onClicked: {
            if (menu.task.model.HasLauncher) {
                menu.tasksModel.requestRemoveLauncher(menu.task.model.LauncherUrlWithoutIcon);
            } else {
                menu.tasksModel.requestAddLauncher(menu.task.model.LauncherUrl);
            }
        }
    }

    PlasmaExtras.MenuItem {
        readonly property var configure: Plasmoid.internalAction("configure")

        visible: configure !== null
        text: configure?.text ?? ""
        icon: "configure"
        onClicked: configure.trigger()
    }

    PlasmaExtras.MenuItem {
        visible: menu.task.running
        separator: true
    }

    PlasmaExtras.MenuItem {
        visible: menu.unit !== ""
        text: menu.frozen ? i18ndc("plasma_applet_org.kde.plasma.notifications", "Resume paused job", "Resume")
            : i18ndc("plasma_applet_org.kde.plasma.notifications", "Pause running job", "Pause")
        icon: menu.frozen ? "media-playback-start" : "media-playback-pause"
        onClicked: menu.changeUnit(menu.frozen ? "ThawUnit" : "FreezeUnit", [new DBus.string(menu.unit)], "(s)")
    }

    PlasmaExtras.MenuItem {
        visible: menu.task.running
        text: menu.task.titled ? i18ndc("plasma_applet_org.kde.plasma.taskmanager", "@info:tooltip Close this window", "Close window")
            : i18ndc("plasma_applet_org.kde.plasma.taskmanager", "Quit media player app", "Quit")
        icon: menu.task.titled ? "window-close" : "application-exit"
        onClicked: menu.tasksModel.requestClose(menu.task.modelIndex())
    }

    PlasmaExtras.MenuItem {
        visible: menu.forceQuit && menu.unit !== ""
        text: i18n("Force Quit")
        icon: "process-stop"
        onClicked: menu.changeUnit("KillUnit", [new DBus.string(menu.unit), new DBus.string("all"), new DBus.int32(9)], "(ssi)")
    }
}
