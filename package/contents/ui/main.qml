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
    // One square cell per item: a 48 px icon in a 62 px tile, 1 px clear of the panel edges.
    readonly property real unit: thickness / 64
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

    // The item being dragged and the index it would take if dropped now.
    property Item dragItem: null
    property int dragTarget: -1
    // Neighbors glide while an item is dragged, but not when the drop changes the list.
    property bool sliding: false
    // Items present at start appear at once; later ones grow in.
    property bool settled: false
    // Items added and removed since the last reconcile().
    property var arrivals: []
    property var departures: []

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
    // Use the whole panel height, as Plasma's own task manager does.
    Plasmoid.constraintHints: Plasmoid.CanFillArea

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

    function start(item: Item): real {
        return vertical ? item.y : item.x;
    }

    function startDrag(item: Item): bool {
        if (dragItem) {
            return false;
        }
        dragTarget = item.index;
        dragItem = item;
        sliding = true;
        return true;
    }

    // Picks the slot under the dragged item and keeps the item within its own section.
    function dragTo(item: Item, offset: real): real {
        const section = item.section;
        const last = section.itemAt(section.count - 1);
        const from = start(item);
        offset = Math.max(start(section.itemAt(0)) - from, Math.min(offset, start(last) + last.extent - from - item.extent));
        const center = from + offset + item.extent / 2;
        const half = (item.extent + strip.rowSpacing) / 2;
        let target = item.index;
        for (let i = 0; i < section.count; ++i) {
            const other = section.itemAt(i);
            const otherCenter = start(other) + other.extent / 2;
            if (i > item.index && center > otherCenter - half) {
                ++target;
            } else if (i < item.index && center < otherCenter + half) {
                --target;
            }
        }
        dragTarget = target;
        return offset;
    }

    function shiftFor(item: Item): real {
        if (!dragItem || item === dragItem || item.section !== dragItem.section) {
            return 0;
        }
        const step = dragItem.extent + strip.rowSpacing;
        const from = dragItem.index;
        return item.index > from && item.index <= dragTarget ? -step : item.index < from && item.index >= dragTarget ? step : 0;
    }

    // Distance from the item to the slot it will take.
    function slotOffset(item: Item): real {
        const other = item.section.itemAt(dragTarget);
        if (!other || other === item) {
            return 0;
        }
        return start(other) - start(item) + (dragTarget > item.index ? other.extent - item.extent : 0);
    }

    function finishDrag(item: Item): void {
        const target = dragTarget;
        sliding = false;
        dragItem = null;
        if (target === item.index || target >= item.section.count) {
            return;
        }
        if (item.section === tasks) {
            tasksModel.move(item.index, target);
            tasksModel.syncLaunchers();
        } else {
            resourceModel.move(item.index, target, 1);
            setList("resources", Array.from({length: resourceModel.count}, (_, i) => resourceModel.get(i).entry));
        }
    }

    function itemAdded(item: Item): void {
        // A first guess, so that a new item never takes its full room for a frame.
        const known = departures.some(old => old.key === item.key)
            || Array.from({length: item.section.count}, (_, i) => item.section.itemAt(i)).some(other => other && other !== item && other.key === item.key);
        item.shown = known || !settled ? 1 : 0;
        arrivals.push(item);
        Qt.callLater(reconcile);
    }

    function itemRemoved(section: Repeater, index: int, item: Item): void {
        const at = arrivals.indexOf(item);
        if (at >= 0) {
            arrivals.splice(at, 1);
            return;
        }
        departures.push({section: section, index: index, key: item.key, extent: item.extent, hop: item.hop});
        Qt.callLater(reconcile);
    }

    // The tasks model replaces an app's item when it starts or quits, and all items when the order
    // is saved. Only apps that really came or went are animated.
    function reconcile(): void {
        const gone = departures;
        const added = arrivals;
        departures = [];
        arrivals = [];
        for (const item of added) {
            const at = gone.findIndex(old => old.section === item.section && old.key === item.key);
            item.enter(at >= 0 ? gone.splice(at, 1)[0] : null);
        }
        // The next item, or the previous one at the end, closes the room a removed item took.
        for (const old of gone) {
            const next = old.section.itemAt(old.index);
            (next ?? old.section.itemAt(old.index - 1))?.closeGap(old.extent + strip.rowSpacing, !next);
        }
    }

    // Changes only what differs, so the other pinned files keep their pictures.
    function syncResources(): void {
        const list = Array.from(Plasmoid.configuration.resources);
        for (let i = resourceModel.count - 1; i >= 0; --i) {
            if (!list.includes(resourceModel.get(i).entry)) {
                resourceModel.remove(i);
            }
        }
        list.forEach((entry, i) => {
            let at = i;
            while (at < resourceModel.count && resourceModel.get(at).entry !== entry) {
                ++at;
            }
            if (at === resourceModel.count) {
                resourceModel.insert(i, {entry: entry});
            } else if (at !== i) {
                resourceModel.move(at, i, 1);
            }
        });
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

    Component.onCompleted: {
        loadBadges();
        syncResources();
    }

    Timer {
        interval: 1500
        running: true
        onTriggered: root.settled = true
    }

    ListModel {
        id: resourceModel
    }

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
        function onResourcesChanged(): void { root.syncResources(); }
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
            onItemAdded: (index, item) => root.itemAdded(item)
            onItemRemoved: (index, item) => root.itemRemoved(tasks, index, item)
            delegate: TaskItem {
                dock: root
                section: tasks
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
            model: resourceModel
            onItemAdded: (index, item) => root.itemAdded(item)
            onItemRemoved: (index, item) => root.itemRemoved(resources, index, item)
            delegate: ResourceItem {
                dock: root
                section: resources
            }
        }
    }
}
