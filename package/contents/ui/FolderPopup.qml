pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

// Contents of a pinned folder. Created on click, destroyed when it closes.
PlasmaCore.PopupPlasmaWindow {
    id: popup

    required property var resource
    readonly property int maximum: 64
    readonly property int cell: Kirigami.Units.gridUnit * 5

    visualParent: resource
    popupDirection: {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.LeftEdge:
            return Qt.RightEdge;
        case PlasmaCore.Types.TopEdge:
            return Qt.BottomEdge;
        case PlasmaCore.Types.RightEdge:
            return Qt.LeftEdge;
        default:
            return Qt.TopEdge;
        }
    }
    removeBorderStrategy: PlasmaCore.PopupPlasmaWindow.Never
    margin: Kirigami.Units.smallSpacing
    animated: true
    width: mainItem.implicitWidth + leftPadding + rightPadding
    height: mainItem.implicitHeight + topPadding + bottomPadding
    hideOnWindowDeactivate: true
    onVisibleChanged: if (!visible) popup.destroy()

    mainItem: Item {
        implicitWidth: popup.cell * 4
        implicitHeight: Math.min(Math.max(1, Math.ceil(grid.count / 4)) * popup.cell, popup.cell * 4)

        Keys.onEscapePressed: popup.visible = false

        FolderListModel {
            id: entries
            folder: popup.resource.url
            showDirsFirst: true
        }

        PlasmaComponents3.Label {
            anchors.centerIn: parent
            visible: entries.status === FolderListModel.Ready && entries.count === 0
            text: i18nd("dolphin", "Folder is empty")
        }

        GridView {
            id: grid

            anchors.fill: parent
            clip: true
            focus: true
            cellWidth: popup.cell
            cellHeight: popup.cell
            boundsBehavior: Flickable.StopAtBounds
            model: Math.min(entries.count, popup.maximum)

            PlasmaComponents3.ScrollBar.vertical: PlasmaComponents3.ScrollBar {}

            delegate: MouseArea {
                id: entry

                required property int index
                readonly property url url: entries.get(index, "fileUrl") ?? ""
                readonly property string name: entries.get(index, "fileName") ?? ""
                readonly property bool isFolder: entries.get(index, "fileIsDir") ?? false
                readonly property string suffix: (entries.get(index, "fileSuffix") ?? "").toLowerCase()

                function open(): void {
                    Qt.openUrlExternally(url);
                    popup.visible = false;
                }

                width: popup.cell
                height: popup.cell
                hoverEnabled: true
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: name
                Accessible.onPressAction: open()
                Keys.onReturnPressed: open()
                onClicked: open()

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: Kirigami.Units.cornerRadius
                    color: Qt.alpha(Kirigami.Theme.textColor, entry.containsMouse || entry.activeFocus ? 0.1 : 0)
                }

                Kirigami.Icon {
                    anchors.fill: thumbnail
                    source: popup.resource.iconFor(entry.isFolder, entry.suffix)
                    visible: thumbnail.status !== Image.Ready
                }

                Image {
                    id: thumbnail

                    anchors.top: parent.top
                    anchors.topMargin: Kirigami.Units.smallSpacing * 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Kirigami.Units.iconSizes.large
                    height: width
                    source: !entry.isFolder && popup.resource.imageSuffixes.includes(entry.suffix) ? entry.url : ""
                    sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                }

                PlasmaComponents3.Label {
                    anchors.top: thumbnail.bottom
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: Kirigami.Units.smallSpacing
                    text: entry.name
                    textFormat: Text.PlainText
                    font: Kirigami.Theme.smallFont
                    elide: Text.ElideMiddle
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
}
