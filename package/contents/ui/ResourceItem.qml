pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.workspace.dbus as DBus
import org.kde.kirigami as Kirigami

Item {
    id: resource

    required property string modelData
    required property int index
    required property var dock

    readonly property url url: modelData
    readonly property bool isLocal: url.toString().startsWith("file:")
    readonly property string fileName: decodeURIComponent(url.toString().replace(/\/$/, "").split("/").pop())
    readonly property string suffix: (/\.([^.]+)$/.exec(fileName)?.[1] ?? "").toLowerCase()
    readonly property var imageSuffixes: ["png", "jpg", "jpeg", "gif", "webp", "svg", "avif", "bmp"]
    readonly property bool isImage: isLocal && !isDir && imageSuffixes.includes(suffix)
    property bool isDir: false
    // Newest pictures of a pinned folder, shown as a fan when there are at least two.
    property var photos: []
    property var popup: null

    implicitWidth: dock.itemSize
    implicitHeight: dock.itemSize
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight
    Layout.alignment: Qt.AlignCenter
    z: mouse.dragging ? 1 : 0
    transform: Translate {
        x: resource.dock.vertical ? 0 : mouse.dragOffset
        y: resource.dock.vertical ? mouse.dragOffset : 0
    }

    Component.onCompleted: probe()

    // shortcut: icon picked from the file suffix, not the MIME database; upgrade to a C++ plugin with KIO if the guess is often wrong.
    function iconFor(folder: bool, suffix: string): string {
        if (folder) {
            return "folder";
        }
        const groups = {
            "image-x-generic": imageSuffixes,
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

    // Learns whether a path without a known suffix is a folder: a file does not list itself as one.
    // shortcut: runs once per start, so a folder's fan of photos is as old as the session.
    function probe(): void {
        if (!isLocal || iconFor(false, suffix) !== "text-x-generic" || suffix === "txt") {
            return;
        }
        const path = url.toString().replace(/\/$/, "");
        const name = decodeURIComponent(path.split("/").pop());
        lister.createObject(resource, {
            folder: path.replace(/\/[^\/]*$/, "") || "file:///",
            nameFilters: [name.replace(/[\[\]*?]/g, "?")],
            showFiles: false,
            done: parent => {
                for (let i = 0; i < parent.count; ++i) {
                    resource.isDir = resource.isDir || parent.get(i, "fileName") === name;
                }
                if (resource.isDir) {
                    lister.createObject(resource, {
                        folder: resource.url,
                        nameFilters: resource.imageSuffixes.map(suffix => "*." + suffix),
                        showDirs: false,
                        sortField: FolderListModel.Time,
                        done: images => resource.photos = Array.from({length: Math.min(3, images.count)}, (_, i) => images.get(i, "fileUrl"))
                    });
                }
            }
        });
    }

    function open(): void {
        if (!isDir) {
            Qt.openUrlExternally(url);
        } else if (popup) {
            popup.visible = false;
        } else {
            toolTip.hideImmediately();
            popup = popupComponent.createObject(resource, {resource: resource});
            popup.visible = true;
        }
    }

    // One listing, then gone, so no folder stays in memory or watched.
    Component {
        id: lister

        FolderListModel {
            property var done

            showHidden: true
            showDotAndDotDot: false
            onStatusChanged: {
                if (status === FolderListModel.Ready) {
                    done(this);
                    destroy();
                }
            }
        }
    }

    Component {
        id: popupComponent
        FolderPopup {}
    }

    Component {
        id: menuComponent

        PlasmaExtras.Menu {
            id: menu

            visualParent: resource
            placement: resource.dock.menuPlacement
            onStatusChanged: if (status === PlasmaExtras.Menu.Closed) menu.destroy()

            PlasmaExtras.MenuItem {
                text: i18nd("kio6", "Open")
                icon: "document-open"
                onClicked: Qt.openUrlExternally(resource.url)
            }

            PlasmaExtras.MenuItem {
                visible: resource.isLocal
                text: i18nd("kio6", "Open Containing Folder")
                icon: "document-open-folder"
                onClicked: DBus.SessionBus.asyncCall({
                    service: "org.freedesktop.FileManager1",
                    path: "/org/freedesktop/FileManager1",
                    iface: "org.freedesktop.FileManager1",
                    member: "ShowItems",
                    arguments: [[resource.url.toString()], ""],
                    signature: "(ass)",
                }, () => {}, error => console.warn("Horizon Dock:", error.message))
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
        radius: resource.dock.tileRadius
        color: Qt.alpha(Kirigami.Theme.textColor, mouse.containsMouse ? 0.09 : 0)

        Behavior on color {
            ColorAnimation { duration: Kirigami.Units.shortDuration }
        }

        Kirigami.Icon {
            anchors.centerIn: parent
            width: resource.dock.iconSize
            height: width
            source: resource.isLocal ? resource.iconFor(resource.isDir, resource.suffix) : "internet-web-browser"
            visible: !resource.isImage && resource.photos.length < 2 || resource.isImage && thumbnail.item?.status !== Image.Ready
            scale: resource.dock.magnify(resource)
        }

        // Singularity shows pinned images as small white-framed photos.
        component Photo: Kirigami.ShadowedImage {
            radius: resource.dock.pictureRadius
            border.width: 2
            border.color: "white"
            shadow.size: 4
            shadow.yOffset: 1
            shadow.color: Qt.rgba(0, 0, 0, 0.35)
            sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: status === Image.Ready
        }

        Loader {
            id: thumbnail

            anchors.centerIn: parent
            active: resource.isImage
            scale: resource.dock.magnify(resource)
            sourceComponent: Photo {
                width: resource.dock.pictureSize
                height: width
                source: resource.url
            }
        }

        Repeater {
            model: resource.photos.length < 2 ? 0 : resource.photos.length

            Photo {
                required property int index

                anchors.centerIn: parent
                anchors.horizontalCenterOffset: Math.round((index - (resource.photos.length - 1) / 2) * 9 * resource.dock.unit)
                width: Math.round(32 * resource.dock.unit)
                height: width
                radius: Math.round(7 * resource.dock.unit)
                rotation: (index - (resource.photos.length - 1) / 2) * 12
                source: resource.photos[index]
            }
        }

        PlasmaCore.ToolTipArea {
            id: toolTip

            anchors.fill: parent
            active: !mouse.dragging && !resource.popup
            location: Plasmoid.location
            mainText: resource.isLocal ? resource.fileName : resource.url.toString().replace(/^https?:\/\//, "").replace(/\/$/, "")

            DockMouse {
                id: mouse

                anchors.fill: parent
                item: resource
                dock: resource.dock
                Accessible.name: toolTip.mainText

                onActivated: button => {
                    if (button === Qt.RightButton) {
                        menuComponent.createObject(resource).openRelative();
                    } else {
                        resource.open();
                    }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            visible: mouse.activeFocus
            radius: parent.radius
            color: "transparent"
            border.width: 2
            border.color: Kirigami.Theme.focusColor
        }
    }
}
