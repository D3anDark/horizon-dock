pragma ComponentBehavior: Bound

import QtQuick

import org.kde.plasma.components as PlasmaComponents3

Grid {
    id: controls

    required property var task
    readonly property real unit: task.unit
    readonly property bool vertical: task.dock.vertical

    component ControlButton: PlasmaComponents3.ToolButton {
        width: Math.round(32 * controls.unit)
        height: width
        focusPolicy: Qt.TabFocus
        display: PlasmaComponents3.AbstractButton.IconOnly
    }

    columns: vertical ? 1 : 3
    spacing: Math.round(2 * unit)
    rightPadding: vertical ? 0 : Math.round(10 * unit)
    bottomPadding: vertical ? Math.round(10 * unit) : 0

    ControlButton {
        text: i18ndc("plasma_applet_org.kde.plasma.taskmanager", "Play previous track", "Previous Track")
        icon.name: "media-skip-backward-symbolic"
        enabled: controls.task.player?.canGoPrevious ?? false
        onClicked: controls.task.player.Previous()
    }

    ControlButton {
        text: controls.task.playing ? i18ndc("plasma_applet_org.kde.plasma.taskmanager", "Pause playback", "Pause")
            : i18ndc("plasma_applet_org.kde.plasma.taskmanager", "Start playback", "Play")
        icon.name: controls.task.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
        onClicked: controls.task.player.PlayPause()
    }

    ControlButton {
        text: i18ndc("plasma_applet_org.kde.plasma.taskmanager", "Play next track", "Next Track")
        icon.name: "media-skip-forward-symbolic"
        enabled: controls.task.player?.canGoNext ?? false
        onClicked: controls.task.player.Next()
    }
}
