import QtQuick

// Click, keyboard and drag-to-reorder handling shared by apps and pinned files.
MouseArea {
    id: area

    required property Item item
    required property var dock

    property real pressPosition: 0
    property real dragOffset: 0
    property bool dragging: false

    signal activated(int button, int modifiers)

    function position(event: var): real {
        const point = mapToItem(item.parent, event.x, event.y);
        return dock.vertical ? point.y : point.x;
    }

    function endDrag(): void {
        dragOffset = 0;
        Qt.callLater(() => area.dragging = false);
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
        dragging = dragging || Math.abs(offset) >= Application.styleHints.startDragDistance;
        dragOffset = dragging ? offset : 0;
    }
    onReleased: event => {
        if (dragging) {
            dock.moveItem(item, position(event));
            endDrag();
        }
    }
    onCanceled: endDrag()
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
