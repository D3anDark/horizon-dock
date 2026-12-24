import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami

// Placement and motion shared by apps and pinned files.
Item {
    id: dockItem

    required property int index
    required property var dock
    required property Repeater section
    required property DockMouse handle
    // Identifies the app or file when the model replaces its item.
    required property string key

    // Length along the dock.
    property real extent: dock.itemSize
    property bool hovered: handle.containsMouse
    // Grows from 0 to 1 when the item is added.
    property real shown: 1
    // False until the item has its first size, so that it does not animate to it.
    property bool placed: false
    // Current height of the launch hop.
    property real hop: 0
    // Room a removed neighbor left behind, closing over time.
    property real gap: 0
    property bool gapAfter: false
    // How far the item steps aside for the one being dragged.
    property real shift: dock.shiftFor(this)
    property real faceScale: handle.pressed && !handle.dragging ? 0.94
        : !Number.isNaN(dock.pointer) ? dock.magnify(this)
        : handle.landing ? 1
        : hovered || handle.dragging ? 1.08 : 1

    // old describes the item this one replaces, null for a new app or file.
    function enter(old: var): void {
        placed = true;
        if (old) {
            shown = 1;
            hop = old.hop;
            land.start();
        } else if (dock.settled) {
            shown = 0;
            appear.start();
        }
    }

    function closeGap(size: real, after: bool): void {
        gapAfter = after;
        gapAnimation.from = gap + size;
        gapAnimation.restart();
    }

    implicitWidth: dock.vertical ? dock.itemSize : extent
    implicitHeight: dock.vertical ? extent : dock.itemSize
    opacity: shown
    z: handle.dragging ? 1 : 0

    Layout.preferredWidth: dock.vertical ? implicitWidth : extent * shown
    Layout.preferredHeight: dock.vertical ? extent * shown : implicitHeight
    Layout.alignment: Qt.AlignCenter
    Layout.leftMargin: !dock.vertical && !gapAfter ? gap : 0
    Layout.rightMargin: !dock.vertical && gapAfter ? gap : 0
    Layout.topMargin: dock.vertical && !gapAfter ? gap : 0
    Layout.bottomMargin: dock.vertical && gapAfter ? gap : 0

    transform: [
        Scale {
            origin.x: dockItem.dock.vertical ? dockItem.width / 2 : 0
            origin.y: dockItem.dock.vertical ? 0 : dockItem.height / 2
            xScale: dockItem.shown
            yScale: dockItem.shown
        },
        Translate {
            readonly property real offset: dockItem.shift + dockItem.handle.dragOffset
            x: dockItem.dock.vertical ? 0 : offset
            y: dockItem.dock.vertical ? offset : 0
        }
    ]

    NumberAnimation {
        id: land
        target: dockItem
        property: "hop"
        to: 0
        duration: Kirigami.Units.longDuration
        easing.type: Easing.InQuad
    }

    NumberAnimation {
        id: appear
        target: dockItem
        property: "shown"
        to: 1
        duration: Kirigami.Units.longDuration
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: gapAnimation
        target: dockItem
        property: "gap"
        to: 0
        duration: Kirigami.Units.longDuration
        easing.type: Easing.OutCubic
    }

    Behavior on shift {
        enabled: dockItem.dock.sliding
        NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    }

    Behavior on faceScale {
        NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
    }
}
