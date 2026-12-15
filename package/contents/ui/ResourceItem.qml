pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

Item {
    id: resource

    required property string modelData
    required property var dock

    readonly property url url: modelData
    readonly property bool isLocal: url.toString().startsWith("file:")
    readonly property string fileName: decodeURIComponent(url.toString().replace(/\/$/, "").split("/").pop())
    readonly property string suffix: probe.count > 0 ? probe.get(0, "fileSuffix").toLowerCase() : ""
    // The probe lists files only, so a local path it does not find is taken for a folder.
    readonly property bool isDir: isLocal && probe.status === FolderListModel.Ready && probe.count === 0
    readonly property bool isImage: ["png", "jpg", "jpeg", "gif", "webp", "svg", "avif", "bmp"].includes(suffix)

    implicitWidth: dock.itemSize
    implicitHeight: dock.itemSize + dock.dotRow
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight
    Layout.alignment: Qt.AlignTop | Qt.AlignHCenter

    // shortcut: icon picked from the file suffix, not the MIME database; upgrade to a C++ plugin with KIO if the guess is often wrong.
    function iconName(): string {
        if (!isLocal) {
            return "internet-web-browser";
        }
        if (isDir) {
            return "folder";
        }
        const groups = {
            "application-pdf": ["pdf"],
            "video-x-generic": ["mp4", "mkv", "webm", "mov", "avi"],
            "audio-x-generic": ["mp3", "flac", "ogg", "opus", "wav", "m4a"],
            "package-x-generic": ["zip", "tar", "gz", "xz", "zst", "7z", "rar"],
        };
        for (const name in groups) {
            if (groups[name].includes(suffix)) {
                return name;
            }
        }
        return "text-x-generic";
    }

    // Lists only this one entry of the parent folder, to learn its suffix.
    // shortcut: names with glob characters ([, ], *, ?) and deleted files show as folders; upgrade with the KIO plugin above.
    FolderListModel {
        id: probe

        folder: resource.isLocal ? resource.url.toString().replace(/\/[^\/]*\/?$/, "") : ""
        nameFilters: [resource.fileName]
        showDirs: false
        showHidden: true
        showDotAndDotDot: false
    }

    Component {
        id: menuComponent

        PlasmaExtras.Menu {
            id: menu

            visualParent: resource
            placement: Plasmoid.location === PlasmaCore.Types.TopEdge ? PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
                : Plasmoid.location === PlasmaCore.Types.LeftEdge ? PlasmaExtras.Menu.RightPosedTopAlignedPopup
                : Plasmoid.location === PlasmaCore.Types.RightEdge ? PlasmaExtras.Menu.LeftPosedTopAlignedPopup
                : PlasmaExtras.Menu.TopPosedLeftAlignedPopup
            onStatusChanged: if (status === PlasmaExtras.Menu.Closed) menu.destroy()

            PlasmaExtras.MenuItem {
                text: i18n("Open")
                icon: "document-open"
                onClicked: Qt.openUrlExternally(resource.url)
            }

            PlasmaExtras.MenuItem {
                text: i18n("Remove from Dock")
                icon: "list-remove"
                onClicked: resource.dock.toggleInList("resources", resource.modelData)
            }
        }
    }

    Rectangle {
        width: resource.dock.itemSize
        height: width
        radius: Math.round(8 * resource.dock.unit)
        color: mouse.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.15) : "transparent"

        Behavior on color {
            ColorAnimation { duration: Kirigami.Units.longDuration }
        }

        Kirigami.Icon {
            anchors.centerIn: parent
            width: resource.dock.iconSize
            height: width
            source: resource.iconName()
            visible: !thumbnail.visible
        }

        // Singularity shows pinned images as small white-framed photos.
        Kirigami.ShadowedImage {
            id: thumbnail

            anchors.centerIn: parent
            width: Math.round(resource.dock.iconSize * 0.85)
            height: width
            radius: Math.round(8 * resource.dock.unit)
            border.width: 2
            border.color: "white"
            shadow.size: 4
            shadow.yOffset: 1
            shadow.color: Qt.rgba(0, 0, 0, 0.35)
            source: resource.isImage ? resource.url : ""
            sourceSize: Qt.size(width, height)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: resource.isImage && status === Image.Ready
        }

        PlasmaCore.ToolTipArea {
            anchors.fill: parent
            location: Plasmoid.location
            mainText: resource.isLocal ? resource.fileName : resource.url.toString().replace(/^https?:\/\//, "").replace(/\/$/, "")

            MouseArea {
                id: mouse

                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                Accessible.role: Accessible.Button
                Accessible.name: resource.fileName

                onClicked: event => {
                    if (event.button === Qt.RightButton) {
                        menuComponent.createObject(resource).openRelative();
                    } else {
                        Qt.openUrlExternally(resource.url);
                    }
                }
            }
        }
    }
}
