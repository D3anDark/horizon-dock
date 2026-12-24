import QtQuick

import org.kde.kirigami as Kirigami

// Click, keyboard and drag-to-reorder handling shared by apps and pinned files.
MouseArea {
    id: area

    required property Item item
    required property var dock

    property real pressPosition: 0
    property real dragOffset: 0
    property bool dragging: false
    readonly property alias landing: settling.running

    signal activated(int button, int modifiers)

    function position(event: var): real {
        const point = mapToItem(item.parent, event.x, event.y);
        return dock.vertical ? point.y : point.x;
    }

    // Glides into the free slot first; the list changes once the item is there, so nothing jumps.
    function settle(): void {
        settling.to = dock.slotOffset(item);
        settling.start();
    }

    NumberAnimation {
        id: settling
        target: area
        property: "dragOffset"
        duration: Kirigami.Units.longDuration
        easing.type: Easing.OutCubic
        onFinished: {
            area.dragOffset = 0;
            // The click that ends a drag arrives after this.
            Qt.callLater(() => area.dragging = false);
            // Last, because saving the order replaces this item.
            area.dock.finishDrag(area.item);
        }
    }

    hoverEnabled: true
    preventStealing: true
    activeFocusOnTab: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    Accessible.role: Accessible.Button
    Accessible.onPressAction: activated(Qt.LeftButton, 0)

    onPressed: event => pressPosition = position(event)
    onPositionChanged: event => {
        if (!(event.buttons & Qt.LeftButton)) {
            return;
        }
        const offset = position(event) - pressPosition;
        if (dragging) {
            dragOffset = settling.running ? dragOffset : dock.dragTo(item, offset);
        } else if (Math.abs(offset) >= Application.styleHints.startDragDistance && dock.startDrag(item)) {
            dragging = true;
            pressPosition += offset;
        }
    }
    onReleased: {
        if (dragging && !settling.running) {
            settle();
        }
    }
    onCanceled: {
        if (dragging && !settling.running) {
            dock.dragTarget = item.index;
            settle();
        }
    }
    onClicked: event => {
        if (!dragging) {
            activated(event.button, event.modifiers);
        }
    }

    Keys.onPressed: event => {
        if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) {
            activated(Qt.LeftButton, event.modifiers);
        } else if (event.key === Qt.Key_Menu) {
            activated(Qt.RightButton, event.modifiers);
        } else {
            return;
        }
        event.accepted = true;
    }
}
