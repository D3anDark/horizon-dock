pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.private.mpris as Mpris

Item {
    id: task

    required property var model
    required property int index
    required property var dock

    readonly property real unit: dock.unit
    readonly property bool running: !model.IsLauncher && !model.IsStartup
    readonly property string launcherKey: model.LauncherUrlWithoutIcon.toString()
    readonly property Mpris.PlayerContainer player: {
        dock.mprisRevision;
        return dock.mpris.playerForLauncherUrl(model.LauncherUrlWithoutIcon, model.AppPid);
    }
    readonly property bool hasPlayer: player !== null && player.canControl
    readonly property bool playing: hasPlayer && player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool showArt: hasPlayer && player.artUrl.toString() !== "" && art.status === Image.Ready
    readonly property bool keepExpanded: Plasmoid.configuration.expandedPlayers.includes(launcherKey)
    readonly property bool expanded: hasPlayer && (pillHover.hovered || keepExpanded)

    implicitWidth: dock.vertical ? dock.itemSize : pill.width
    implicitHeight: pill.height + dock.dotRow
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight
    Layout.alignment: Qt.AlignTop | Qt.AlignHCenter

    function modelIndex(): var {
        return dock.tasksModel.makeModelIndex(index);
    }

    function activate(): void {
        const tasks = dock.tasksModel;
        if (model.IsGroupParent) {
            const count = tasks.rowCount(modelIndex());
            let next = 0;
            for (let i = 0; i < count; ++i) {
                if (tasks.data(tasks.makeModelIndex(index, i), TaskManager.AbstractTasksModel.IsActive)) {
                    next = (i + 1) % count;
                    break;
                }
            }
            tasks.requestActivate(tasks.makeModelIndex(index, next));
        } else if (model.IsActive && !model.IsMinimized) {
            tasks.requestToggleMinimized(modelIndex());
        } else {
            tasks.requestActivate(modelIndex());
        }
    }

    function publishGeometry(): void {
        if (!running) {
            return;
        }
        const origin = tile.mapToGlobal(0, 0);
        dock.tasksModel.requestPublishDelegateGeometry(modelIndex(), Qt.rect(origin.x, origin.y, tile.width, tile.height), tile);
    }

    // Debounced: x changes every frame while a neighbor's media controls slide open.
    onXChanged: geometryTimer.restart()
    onYChanged: geometryTimer.restart()
    onRunningChanged: geometryTimer.restart()
    Component.onCompleted: geometryTimer.restart()

    Timer {
        id: geometryTimer
        interval: 250
        onTriggered: task.publishGeometry()
    }

    Component {
        id: menuComponent
        TaskMenu {}
    }

    Rectangle {
        id: pill

        readonly property int leadPad: task.hasPlayer ? Math.round(2 * task.unit) : 0
        readonly property int trailPad: task.hasPlayer ? Math.round(6 * task.unit) : 0

        anchors.horizontalCenter: parent.horizontalCenter
        width: task.dock.vertical ? task.dock.itemSize : content.width + leadPad + trailPad
        height: task.dock.vertical ? content.height + leadPad + trailPad : task.dock.itemSize
        radius: Math.round(14 * task.unit)
        color: task.hasPlayer ? Qt.alpha(Kirigami.Theme.textColor, pillHover.hovered ? 0.20 : 0.10) : "transparent"

        Behavior on color {
            ColorAnimation { duration: Kirigami.Units.shortDuration }
        }

        HoverHandler {
            id: pillHover
            onHoveredChanged: if (hovered) task.publishGeometry()
        }

        // Singularity's 1 px highlight along the top edge of a pill that carries a widget.
        Rectangle {
            visible: task.hasPlayer
            x: pill.radius
            width: pill.width - 2 * pill.radius
            height: 1
            color: Qt.rgba(1, 1, 1, 0.2)
        }

        Grid {
            id: content

            x: task.dock.vertical ? 0 : pill.leadPad
            y: task.dock.vertical ? pill.leadPad : 0
            columns: task.dock.vertical ? 1 : 2

            Rectangle {
                id: tile

                width: task.dock.itemSize
                height: task.dock.itemSize
                radius: Math.round(8 * task.unit)
                color: task.model.IsActive ? Qt.alpha(Kirigami.Theme.textColor, 0.18)
                    : (mouse.containsMouse && !task.hasPlayer) ? Qt.alpha(Kirigami.Theme.textColor, 0.15) : "transparent"
                border.width: task.model.IsActive ? 1 : 0
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

                Behavior on color {
                    ColorAnimation { duration: Kirigami.Units.longDuration }
                }

                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: task.dock.iconSize
                    height: width
                    source: task.model.decoration
                    visible: !task.showArt
                }

                Kirigami.ShadowedImage {
                    id: art

                    anchors.centerIn: parent
                    width: task.dock.iconSize
                    height: width
                    radius: Math.round(8 * task.unit)
                    source: task.hasPlayer ? task.player.artUrl : ""
                    sourceSize: Qt.size(width, height)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: task.showArt

                    Kirigami.Icon {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: Math.round(18 * task.unit)
                        height: width
                        source: task.model.decoration
                    }
                }

                PlasmaCore.ToolTipArea {
                    anchors.fill: parent
                    location: Plasmoid.location
                    mainText: task.hasPlayer && task.player.track ? task.player.track : task.model.display
                    subText: task.hasPlayer && task.player.track ? (task.player.artist || task.model.display) : ""

                    MouseArea {
                        id: mouse

                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        Accessible.role: Accessible.Button
                        Accessible.name: task.model.display

                        onClicked: event => {
                            if (event.button === Qt.RightButton) {
                                menuComponent.createObject(task, {task: task}).openRelative();
                            } else if (event.button === Qt.MiddleButton) {
                                task.dock.tasksModel.requestNewInstance(task.modelIndex());
                            } else {
                                task.activate();
                            }
                        }
                    }
                }
            }

            Item {
                id: suffix

                readonly property bool open: task.expanded

                clip: true
                width: task.dock.vertical ? task.dock.itemSize : (open ? controls.implicitWidth : 0)
                height: task.dock.vertical ? (open ? controls.implicitHeight : 0) : task.dock.itemSize
                visible: task.hasPlayer

                Behavior on width {
                    NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                }
                Behavior on height {
                    NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                }

                Grid {
                    id: controls

                    readonly property int buttonSize: Math.round(28 * task.unit)

                    x: task.dock.vertical ? (parent.width - width) / 2 : 0
                    y: task.dock.vertical ? 0 : (parent.height - height) / 2
                    columns: task.dock.vertical ? 1 : 3
                    spacing: Math.round(2 * task.unit)
                    leftPadding: task.dock.vertical ? 0 : Math.round(4 * task.unit)
                    rightPadding: task.dock.vertical ? 0 : Math.round(2 * task.unit)
                    topPadding: task.dock.vertical ? Math.round(4 * task.unit) : 0
                    bottomPadding: task.dock.vertical ? Math.round(2 * task.unit) : 0

                    PlasmaComponents3.ToolButton {
                        width: controls.buttonSize
                        height: width
                        display: PlasmaComponents3.AbstractButton.IconOnly
                        text: i18n("Previous Track")
                        icon.name: "media-skip-backward-symbolic"
                        enabled: task.hasPlayer && task.player.canGoPrevious
                        onClicked: task.player.Previous()
                    }

                    PlasmaComponents3.ToolButton {
                        width: controls.buttonSize
                        height: width
                        display: PlasmaComponents3.AbstractButton.IconOnly
                        text: task.playing ? i18n("Pause") : i18n("Play")
                        icon.name: task.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                        onClicked: task.player.PlayPause()
                    }

                    PlasmaComponents3.ToolButton {
                        width: controls.buttonSize
                        height: width
                        display: PlasmaComponents3.AbstractButton.IconOnly
                        text: i18n("Next Track")
                        icon.name: "media-skip-forward-symbolic"
                        enabled: task.hasPlayer && task.player.canGoNext
                        onClicked: task.player.Next()
                    }
                }
            }
        }
    }

    Rectangle {
        readonly property bool active: task.model.IsActive

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.bottom
        anchors.verticalCenterOffset: -task.dock.dotRow / 2
        visible: task.running
        width: active ? Math.max(4, Math.round(5 * task.unit)) : Math.max(3, Math.round(3 * task.unit))
        height: width
        radius: width / 2
        color: active ? Kirigami.Theme.textColor : Qt.alpha(Kirigami.Theme.textColor, 0.75)
    }
}
