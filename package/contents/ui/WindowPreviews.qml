pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.pipewire as PipeWire
import org.kde.plasma.components as PlasmaComponents3
import org.kde.taskmanager as TaskManager

// One instance serves the whole dock. Window streams run only while the tooltip is on screen.
RowLayout {
    id: previews

    required property var dock
    property var task: null
    readonly property bool shown: Window.window !== null && Window.window.visible

    readonly property int maximum: 6
    readonly property int total: task === null ? 0 : task.windowCount

    spacing: Kirigami.Units.smallSpacing

    Repeater {
        model: previews.shown ? Math.min(previews.total, previews.maximum) : 0

        delegate: MouseArea {
            id: preview

            required property int index
            readonly property var windowIndex: previews.task.windowIndex(index)
            readonly property string title: previews.dock.tasksModel.data(windowIndex, Qt.DisplayRole) ?? ""
            readonly property bool minimized: previews.dock.tasksModel.data(windowIndex, TaskManager.AbstractTasksModel.IsMinimized) ?? false

            implicitWidth: Kirigami.Units.gridUnit * 11
            implicitHeight: layout.implicitHeight + 2 * layout.anchors.margins
            hoverEnabled: true
            Accessible.role: Accessible.Button
            Accessible.name: title
            onClicked: {
                previews.dock.tasksModel.requestActivate(windowIndex);
                previews.task.hideToolTip();
            }

            Rectangle {
                anchors.fill: parent
                radius: Kirigami.Units.cornerRadius
                color: Qt.alpha(Kirigami.Theme.textColor, preview.containsMouse || close.hovered ? 0.1 : 0)
            }

            ColumnLayout {
                id: layout

                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing

                RowLayout {
                    spacing: Kirigami.Units.smallSpacing

                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: preview.title
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                    }

                    PlasmaComponents3.ToolButton {
                        id: close

                        Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                        Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                        display: PlasmaComponents3.AbstractButton.IconOnly
                        text: i18ndc("plasma_applet_org.kde.plasma.taskmanager", "@info:tooltip Close this window", "Close window")
                        icon.name: "window-close-symbolic"
                        onClicked: previews.dock.tasksModel.requestClose(preview.windowIndex)
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(width * 9 / 16)

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: Kirigami.Units.iconSizes.huge
                        height: width
                        source: previews.task.model.decoration
                        visible: !stream.ready
                    }

                    TaskManager.ScreencastingRequest {
                        id: request
                        uuid: preview.minimized ? "" : (previews.dock.tasksModel.data(preview.windowIndex, TaskManager.AbstractTasksModel.WinIdList)?.[0] ?? "")
                    }

                    PipeWire.PipeWireSourceItem {
                        id: stream

                        anchors.fill: parent
                        nodeId: request.nodeId
                        visible: nodeId > 0
                    }
                }
            }
        }
    }

    PlasmaComponents3.Label {
        visible: previews.total > previews.maximum
        text: "+" + (previews.total - previews.maximum)
        Layout.margins: Kirigami.Units.largeSpacing
    }
}
