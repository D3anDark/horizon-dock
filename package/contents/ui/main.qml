pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.private.mpris as Mpris

PlasmoidItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property int thickness: vertical ? width : height
    // Singularity's default cell: 48 px icon, 6 px padding around it, 7 px running-dot row below.
    readonly property real unit: thickness / (vertical ? 60 : 67)
    readonly property int itemSize: Math.round(60 * unit)
    readonly property int iconSize: Math.round(48 * unit)
    readonly property int dotRow: Math.max(4, Math.round(7 * unit))

    readonly property alias tasksModel: tasksModel
    readonly property alias mpris: mpris
    // playerForLauncherUrl() is a plain call, so bindings re-run it through this counter.
    property int mprisRevision: 0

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

    TaskManager.ActivityInfo {
        id: activityInfo
    }

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    TaskManager.TasksModel {
        id: tasksModel

        screenGeometry: Plasmoid.containment.screenGeometry
        activity: activityInfo.currentActivity
        virtualDesktop: virtualDesktopInfo.currentDesktop
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        sortMode: TaskManager.TasksModel.SortManual
        separateLaunchers: false
        launchInPlace: true
        hideActivatedLaunchers: true

        onLauncherListChanged: Plasmoid.configuration.launchers = launcherList
        Component.onCompleted: launcherList = Plasmoid.configuration.launchers
    }

    Connections {
        target: Plasmoid.configuration
        function onLaunchersChanged(): void { tasksModel.launcherList = Plasmoid.configuration.launchers; }
    }

    Mpris.Mpris2Model {
        id: mpris
    }

    Connections {
        target: mpris
        function onRowsInserted(): void { root.mprisRevision++; }
        function onRowsRemoved(): void { root.mprisRevision++; }
        function onModelReset(): void { root.mprisRevision++; }
        function onDataChanged(): void { root.mprisRevision++; }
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
                } else if (!resources.includes(text)) {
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

        Repeater {
            model: tasksModel
            delegate: TaskItem {
                dock: root
            }
        }

        Rectangle {
            visible: Plasmoid.configuration.resources.length > 0
            color: Qt.alpha(Kirigami.Theme.textColor, 0.18)
            Layout.preferredWidth: root.vertical ? root.itemSize - Math.round(16 * root.unit) : 1
            Layout.preferredHeight: root.vertical ? 1 : root.itemSize - Math.round(16 * root.unit)
            Layout.alignment: Qt.AlignTop | Qt.AlignHCenter
            Layout.topMargin: root.vertical ? 0 : Math.round(8 * root.unit)
            Layout.leftMargin: root.vertical ? Math.round(8 * root.unit) : Math.round(4 * root.unit)
            Layout.rightMargin: Layout.leftMargin
        }

        Repeater {
            model: Plasmoid.configuration.resources
            delegate: ResourceItem {
                dock: root
            }
        }
    }
}
