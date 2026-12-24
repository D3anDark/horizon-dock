pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.private.mpris as Mpris

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int thickness: vertical ? width : height
    // One square cell per item: a 48 px icon in a 62 px tile, 2 px clear of the panel edges.
    readonly property real unit: thickness / 66
    readonly property int itemSize: Math.round(62 * unit)
    readonly property int iconSize: Math.round(48 * unit)
    readonly property int tileRadius: Math.round(16 * unit)
    // Icon themes leave a margin inside the 48 px, so pictures are drawn at the size icons appear.
    readonly property int pictureSize: Math.round(42 * unit)
    readonly property int pictureRadius: Math.round(10 * unit)

    readonly property alias tasksModel: tasksModel
    readonly property alias mpris: mpris
    // playerForLauncherUrl() is a plain call, so bindings re-run it through this counter.
    property int mprisRevision: 0

    // Creates Plasma's own SmartLauncherItem; null when badges are off or unavailable.
    property Component badgeComponent: null
    // Window previews are shared by all apps and first built on the first hover.
    property var previewTask: null
    readonly property Item previews: previewLoader.item as Item
    // Pointer position along the dock, NaN when it is elsewhere or magnification is off.
    readonly property real pointer: !stripHover.hovered ? NaN : vertical ? stripHover.point.position.y : stripHover.point.position.x

    readonly property int menuPlacement: {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.LeftEdge:
            return PlasmaExtras.Menu.RightPosedTopAlignedPopup;
        case PlasmaCore.Types.TopEdge:
            return PlasmaExtras.Menu.BottomPosedLeftAlignedPopup;
        case PlasmaCore.Types.RightEdge:
            return PlasmaExtras.Menu.LeftPosedTopAlignedPopup;
        default:
            return PlasmaExtras.Menu.TopPosedLeftAlignedPopup;
        }
    }

    preferredRepresentation: fullRepresentation

    Layout.minimumWidth: vertical ? -1 : strip.implicitWidth
    Layout.preferredWidth: vertical ? -1 : strip.implicitWidth
    Layout.maximumWidth: vertical ? -1 : strip.implicitWidth
    Layout.minimumHeight: vertical ? strip.implicitHeight : -1
    Layout.preferredHeight: vertical ? strip.implicitHeight : -1
    Layout.maximumHeight: vertical ? strip.implicitHeight : -1

    function setList(key: string, list: var): void {
        Plasmoid.configuration[key] = list;
    }

    function toggleInList(key: string, value: string): void {
        const list = Plasmoid.configuration[key];
        setList(key, list.includes(value) ? list.filter(item => item !== value) : list.concat([value]));
    }

    // Moves an app or pinned file to where it was dropped, within its own section.
    function moveItem(item: Item, position: real): void {
        const repeater = item instanceof TaskItem ? tasks : resources;
        let target = 0;
        for (let i = 0; i < repeater.count; ++i) {
            const other = repeater.itemAt(i);
            const center = vertical ? other.y + other.height / 2 : other.x + other.width / 2;
            target += other !== item && center < position ? 1 : 0;
        }
        if (target === item.index) {
            return;
        }
        if (repeater === tasks) {
            tasksModel.move(item.index, target);
            tasksModel.syncLaunchers();
        } else {
            const list = Array.from(Plasmoid.configuration.resources);
            list.splice(target, 0, list.splice(item.index, 1)[0]);
            setList("resources", list);
        }
    }

    function magnify(item: Item): real {
        const center = vertical ? item.y + item.height / 2 : item.x + item.width / 2;
        const distance = Math.abs(center - pointer) / (2.5 * itemSize);
        return distance < 1 ? 1 + 0.25 * (1 + Math.cos(Math.PI * distance)) / 2 : 1;
    }

    // Debounced: items move every frame while a neighbor's media controls slide open.
    function scheduleGeometry(): void {
        geometryTimer.restart();
    }

    // shortcut: Plasma exposes unread counts only inside its Task Manager applet, so that applet's
    // library is loaded through the qmldir files in backend/. The import that loads it always fails
    // (an applet is not a QML plugin) but registers the types. If it stops working there are no
    // badges and nothing else changes; upgrade to a C++ plugin if the dock ever gets one.
    function loadBadges(): void {
        if (!Plasmoid.configuration.badges || badgeComponent) {
            return;
        }
        const attempt = imports => {
            try {
                Qt.createQmlObject(imports + "\nimport QtQml\nQtObject {}", root).destroy();
                return true;
            } catch (error) {
                return false;
            }
        };
        const types = "import plasma.applet.org.kde.plasma.taskmanager";
        for (const folder of ["", "lib64", "lib", "x86_64-linux-gnu", "aarch64-linux-gnu"]) {
            if (folder !== "") {
                attempt(`import "backend/${folder}"`);
            }
            if (attempt(types)) {
                // Without a parent the garbage collector takes the component away.
                const component = Qt.createComponent("SmartLauncher.qml", Component.PreferSynchronous, root);
                badgeComponent = component.status === Component.Ready ? component : null;
                return;
            }
        }
        console.info("Horizon Dock: Plasma's Task Manager library not found, unread counts are off");
    }

    Component.onCompleted: loadBadges()

    Timer {
        id: geometryTimer
        interval: 250
        onTriggered: {
            for (let i = 0; i < tasks.count; ++i) {
                tasks.itemAt(i).publishGeometry();
            }
        }
    }

    Loader {
        id: previewLoader
        active: root.previewTask !== null && Plasmoid.configuration.windowPreviews
        visible: false
        sourceComponent: WindowPreviews {
            dock: root
            task: root.previewTask
        }
    }

    TaskManager.TasksModel {
        id: tasksModel

        groupMode: Plasmoid.configuration.windowTitles ? TaskManager.TasksModel.GroupDisabled : TaskManager.TasksModel.GroupApplications
        groupInline: false
        sortMode: TaskManager.TasksModel.SortManual
        separateLaunchers: false
        launchInPlace: true
        hideActivatedLaunchers: true
        screenGeometry: Plasmoid.containment.screenGeometry
        filterByScreen: Plasmoid.configuration.currentScreenOnly
        filterByCurrentVirtualDesktop: Plasmoid.configuration.currentDesktopOnly

        onLauncherListChanged: Plasmoid.configuration.launchers = launcherList
        Component.onCompleted: launcherList = Plasmoid.configuration.launchers
    }

    Connections {
        target: Plasmoid.configuration
        function onLaunchersChanged(): void { tasksModel.launcherList = Plasmoid.configuration.launchers; }
        function onBadgesChanged(): void { root.loadBadges(); }
    }

    Mpris.Mpris2Model {
        id: mpris
    }

    Connections {
        target: mpris
        function onRowsInserted(): void { root.mprisRevision++; }
        function onRowsRemoved(): void { root.mprisRevision++; }
        function onModelReset(): void { root.mprisRevision++; }
    }

    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]

        onDropped: drop => {
            let resources = Plasmoid.configuration.resources;
            for (const url of drop.urls) {
                const text = url.toString();
                if (text.endsWith(".desktop")) {
                    tasksModel.requestAddLauncher(url);
                } else if (/^(file|https?):/.test(text) && !resources.includes(text)) {
                    resources = resources.concat([text]);
                }
            }
            root.setList("resources", resources);
            drop.accept(Qt.CopyAction);
        }
    }

    GridLayout {
        id: strip

        anchors.centerIn: parent
        flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        rowSpacing: Math.round(2 * root.unit)
        columnSpacing: rowSpacing

        HoverHandler {
            id: stripHover
            enabled: Plasmoid.configuration.magnification
        }

        Repeater {
            id: tasks
            model: tasksModel
            delegate: TaskItem {
                dock: root
            }
        }

        Rectangle {
            visible: Plasmoid.configuration.resources.length > 0 && tasks.count > 0
            color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
            Layout.preferredWidth: root.vertical ? Math.round(32 * root.unit) : 1
            Layout.preferredHeight: root.vertical ? 1 : Math.round(32 * root.unit)
            Layout.alignment: Qt.AlignCenter
            Layout.margins: Math.round(4 * root.unit)
        }

        Repeater {
            id: resources
            model: Plasmoid.configuration.resources
            delegate: ResourceItem {
                dock: root
            }
        }
    }
}
