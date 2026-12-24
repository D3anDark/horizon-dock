pragma ComponentBehavior: Bound

import QtQuick

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.private.mpris as Mpris

DockItem {
    id: task

    required property var model

    readonly property real unit: dock.unit
    readonly property bool running: !model.IsLauncher && !model.IsStartup
    readonly property string launcherKey: model.LauncherUrlWithoutIcon.toString()
    readonly property int windowCount: !running ? 0 : model.IsGroupParent ? model.ChildCount : 1
    readonly property bool titled: Plasmoid.configuration.windowTitles && running && !dock.vertical
    readonly property var badge: badgeLoader.item
    readonly property Mpris.PlayerContainer player: {
        dock.mprisRevision;
        if (!Plasmoid.configuration.mediaControls) {
            return null;
        }
        return dock.mpris.playerForLauncherUrl(model.LauncherUrlWithoutIcon, model.AppPid);
    }
    // Browsers keep an empty player around that can neither play nor pause.
    readonly property bool hasPlayer: player !== null && player.canControl && (player.canPlay || player.canPause)
    readonly property bool playing: hasPlayer && player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool hasArt: hasPlayer && player.artUrl.toString() !== ""
    readonly property bool keepExpanded: Plasmoid.configuration.expandedPlayers.includes(launcherKey)
    property bool menuOpen: false
    readonly property bool highlighted: pillHover.hovered || menuOpen
    // Set once the pointer rests on the item, so passing over it does not open the controls.
    property bool lingered: false
    readonly property bool expanded: hasPlayer && (lingered || keepExpanded || mouse.activeFocus || controls.activeFocus)

    handle: mouse
    key: launcherKey
    extent: dock.vertical ? pill.height : pill.width
    hovered: highlighted

    function windowIndex(row: int): var {
        return model.IsGroupParent ? dock.tasksModel.makeModelIndex(index, row) : modelIndex();
    }

    function hideToolTip(): void {
        toolTip.hideImmediately();
    }

    function modelIndex(): var {
        return dock.tasksModel.makeModelIndex(index);
    }

    function activate(): void {
        if (!model.IsGroupParent && model.IsActive && !model.IsMinimized) {
            dock.tasksModel.requestToggleMinimized(modelIndex());
        } else {
            activateNext(1);
        }
    }

    // Activates the window step places (1 or -1) after the active one, wrapping around.
    function activateNext(step: int): void {
        const tasks = dock.tasksModel;
        const count = Math.max(1, windowCount);
        let current = step > 0 ? -1 : 0;
        for (let i = 0; i < windowCount; ++i) {
            if (tasks.data(windowIndex(i), TaskManager.AbstractTasksModel.IsActive)) {
                current = i;
                break;
            }
        }
        tasks.requestActivate(windowIndex((current + step + count) % count));
    }

    function openMenu(modifiers: int): void {
        toolTip.hideImmediately();
        menuComponent.createObject(task, {task: task, forceQuit: (modifiers & Qt.ShiftModifier) !== 0}).prepare();
    }

    function publishGeometry(): void {
        if (!running) {
            return;
        }
        const origin = tile.mapToGlobal(0, 0);
        dock.tasksModel.requestPublishDelegateGeometry(modelIndex(), Qt.rect(origin.x, origin.y, tile.width, tile.height), tile);
    }

    onHighlightedChanged: if (!highlighted) lingered = false
    onXChanged: dock.scheduleGeometry()
    onYChanged: dock.scheduleGeometry()
    onRunningChanged: dock.scheduleGeometry()
    Component.onCompleted: dock.scheduleGeometry()

    Timer {
        // Opens before the tooltip appears, so the tooltip does not move.
        interval: 500
        running: task.hasPlayer && pillHover.hovered && !mouse.pressed
        onTriggered: task.lingered = true
    }

    Loader {
        id: badgeLoader
        active: Plasmoid.configuration.badges
        sourceComponent: task.dock.badgeComponent
        onLoaded: item.launcherUrl = Qt.binding(() => task.model.LauncherUrlWithoutIcon)
    }

    Component {
        id: menuComponent
        TaskMenu {
            onStatusChanged: task.menuOpen = status !== PlasmaExtras.Menu.Closed
        }
    }

    Rectangle {
        id: pill

        width: content.width
        height: content.height
        radius: task.dock.tileRadius
        color: task.model.IsDemandingAttention || task.badge?.urgent ? Qt.alpha(Kirigami.Theme.neutralTextColor, 0.3) : Qt.alpha(Kirigami.Theme.textColor,
            task.model.IsActive ? (task.highlighted ? 0.16 : 0.12)
            : task.highlighted && !mouse.landing ? 0.09
            : task.hasPlayer ? 0.05 : 0)

        Behavior on color {
            ColorAnimation { duration: Kirigami.Units.shortDuration }
        }

        HoverHandler {
            id: pillHover
            onHoveredChanged: if (hovered) task.publishGeometry()
        }

        WheelHandler {
            enabled: task.running
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onRotationChanged: {
                // One wheel notch is 15 degrees; touchpads add up smaller steps.
                if (Math.abs(rotation) >= 15) {
                    const step = rotation > 0 ? -1 : 1;
                    rotation = 0;
                    task.activateNext(step);
                }
            }
        }

        Grid {
            id: content

            columns: task.dock.vertical ? 1 : 3

            Item {
                id: tile

                width: task.dock.itemSize
                height: task.dock.itemSize

                Item {
                    id: face

                    anchors.fill: parent
                    scale: task.faceScale
                    transformOrigin: {
                        switch (Plasmoid.location) {
                        case PlasmaCore.Types.LeftEdge:
                            return Item.Left;
                        case PlasmaCore.Types.TopEdge:
                            return Item.Top;
                        case PlasmaCore.Types.RightEdge:
                            return Item.Right;
                        default:
                            return Item.Bottom;
                        }
                    }

                    // Hops away from the screen edge until the app's window opens.
                    transform: Translate {
                        x: Plasmoid.location === PlasmaCore.Types.LeftEdge ? task.hop : Plasmoid.location === PlasmaCore.Types.RightEdge ? -task.hop : 0
                        y: task.dock.vertical ? 0 : Plasmoid.location === PlasmaCore.Types.TopEdge ? task.hop : -task.hop
                    }

                    SequentialAnimation {
                        running: task.model.IsStartup && Kirigami.Units.longDuration > 1
                        loops: Animation.Infinite
                        alwaysRunToEnd: true
                        NumberAnimation { target: task; property: "hop"; to: Math.round(8 * task.unit); duration: 280; easing.type: Easing.OutQuad }
                        NumberAnimation { target: task; property: "hop"; to: 0; duration: 280; easing.type: Easing.InQuad }
                    }

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: task.dock.iconSize
                        height: width
                        roundToIconSize: false
                        source: task.model.decoration
                        visible: artLoader.item?.status !== Image.Ready
                    }

                    Loader {
                        id: artLoader

                        anchors.centerIn: parent
                        active: task.hasArt
                        sourceComponent: Kirigami.ShadowedImage {
                            width: task.dock.pictureSize
                            height: width
                            radius: task.dock.pictureRadius
                            source: task.player?.artUrl ?? ""
                            sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: status === Image.Ready

                            // The backing keeps the app icon readable on any cover.
                            Rectangle {
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: -Math.round(3 * task.unit)
                                width: Math.round(24 * task.unit)
                                height: width
                                radius: Math.round(7 * task.unit)
                                color: Kirigami.Theme.backgroundColor

                                Kirigami.Icon {
                                    anchors.fill: parent
                                    source: task.model.decoration
                                }
                            }
                        }
                    }

                    Loader {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Math.round(3 * task.unit)
                        active: task.badge?.countVisible ?? false
                        sourceComponent: Rectangle {
                            width: Math.max(height, count.implicitWidth + Math.round(10 * task.unit))
                            height: Math.round(22 * task.unit)
                            radius: height / 2
                            // Fixed colors: accent and theme colors can be too dark to read here.
                            color: "#e01b24"

                            // Separates the badge from icons of a similar color.
                            Rectangle {
                                z: -1
                                anchors.fill: parent
                                anchors.margins: -Math.max(1, Math.round(2 * task.unit))
                                radius: height / 2
                                color: Kirigami.Theme.backgroundColor
                            }

                            NumberAnimation on scale {
                                from: 0.4
                                to: 1
                                duration: Kirigami.Units.longDuration
                                easing.type: Easing.OutBack
                            }

                            PlasmaComponents3.Label {
                                id: count
                                anchors.centerIn: parent
                                text: task.badge.count > 99 ? "99+" : task.badge.count
                                color: "white"
                                font.pixelSize: Math.round(15 * task.unit)
                                font.weight: Font.Bold
                                font.features: ({ "tnum": 1 })
                            }
                        }
                    }

                    Loader {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.round(9 * task.unit)
                        active: task.badge?.progressVisible ?? false
                        sourceComponent: Rectangle {
                            width: Math.round(42 * task.unit)
                            height: Math.max(4, Math.round(6 * task.unit))
                            radius: height / 2
                            color: Kirigami.Theme.backgroundColor

                            Rectangle {
                                x: 1
                                y: 1
                                width: Math.max(height, (parent.width - 2) * Math.min(100, task.badge.progress) / 100)
                                height: parent.height - 2
                                radius: height / 2
                                color: Kirigami.Theme.textColor
                            }
                        }
                    }
                }

                // One mark per window, up to three. The first grows when the app is active.
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.max(1, Math.round(2 * task.unit))
                    spacing: Math.max(2, Math.round(3 * task.unit))

                    Repeater {
                        model: Math.min(3, task.windowCount)

                        Rectangle {
                            required property int index
                            readonly property bool active: task.model.IsActive && index === 0

                            width: active ? Math.round(14 * task.unit) : height
                            height: Math.max(3, Math.round(4 * task.unit))
                            radius: height / 2
                            color: Qt.alpha(Kirigami.Theme.textColor, active ? 0.9 : 0.5)

                            Behavior on width {
                                NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                }

                PlasmaCore.ToolTipArea {
                    id: toolTip

                    readonly property bool previews: task.running && Plasmoid.configuration.windowPreviews

                    anchors.fill: parent
                    active: !task.menuOpen && !mouse.dragging
                    location: Plasmoid.location
                    interactive: previews
                    mainText: task.player?.track || task.model.display
                    subText: task.player?.track ? (task.player.artist || task.model.display) : ""
                    mainItem: previews && task.dock.previewTask === task ? task.dock.previews : null
                    onAboutToShow: task.dock.previewTask = previews ? task : null

                    DockMouse {
                        id: mouse

                        anchors.fill: parent
                        item: task
                        dock: task.dock
                        Accessible.name: task.model.display
                        // A dragged item is one tile wide, whatever it had open.
                        onDraggingChanged: task.lingered = false

                        onActivated: (button, modifiers) => {
                            if (button === Qt.RightButton) {
                                task.openMenu(modifiers);
                            } else if (button === Qt.MiddleButton) {
                                task.dock.tasksModel.requestNewInstance(task.modelIndex());
                            } else {
                                toolTip.hideImmediately();
                                task.activate();
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    visible: mouse.activeFocus
                    radius: task.dock.tileRadius
                    color: "transparent"
                    border.width: 2
                    border.color: Kirigami.Theme.focusColor
                }
            }

            Loader {
                active: task.titled
                visible: active
                sourceComponent: PlasmaComponents3.Label {
                    width: Math.min(implicitWidth, Math.round(160 * task.unit))
                    height: task.dock.itemSize
                    rightPadding: Math.round(12 * task.unit)
                    text: task.model.display
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onClicked: event => mouse.activated(event.button, event.modifiers)
                    }
                }
            }

            Item {
                id: suffix

                readonly property bool open: task.expanded

                clip: true
                width: task.dock.vertical ? task.dock.itemSize : (open ? controls.implicitWidth : 0)
                height: task.dock.vertical ? (open ? controls.implicitHeight : 0) : task.dock.itemSize
                visible: task.hasPlayer && (open || (task.dock.vertical ? height : width) > 0)

                Behavior on width {
                    enabled: task.placed
                    NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                }
                Behavior on height {
                    enabled: task.placed
                    NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    onClicked: event => task.openMenu(event.modifiers)
                }

                Loader {
                    id: controls

                    readonly property Item owner: task

                    x: task.dock.vertical ? (parent.width - width) / 2 : 0
                    y: task.dock.vertical ? 0 : (parent.height - height) / 2
                    active: task.hasPlayer
                    sourceComponent: MediaControls {
                        task: controls.owner
                    }
                }
            }
        }
    }
}
