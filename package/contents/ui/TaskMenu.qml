pragma ComponentBehavior: Bound

import QtQuick

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras

PlasmaExtras.Menu {
    id: menu

    required property var task
    readonly property var tasksModel: task.dock.tasksModel

    visualParent: task
    placement: {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.LeftEdge:
            return PlasmaExtras.Menu.RightPosedTopAlignedPopup;
        case PlasmaCore.Types.TopEdge:
            return PlasmaExtras.Menu.BottomPosedLeftAlignedPopup;
        case PlasmaCore.Types.RightEdge:
            return PlasmaExtras.Menu.LeftPosedTopAlignedPopup;
        default:
            return PlasmaExtras.Menu.TopPosedLeftAlignedPopup;
        }
    }

    onStatusChanged: if (status === PlasmaExtras.Menu.Closed) menu.destroy()

    PlasmaExtras.MenuItem {
        text: menu.task.running ? i18n("New Window") : i18n("Open")
        icon: menu.task.running ? "window-new" : "system-run"
        onClicked: menu.tasksModel.requestNewInstance(menu.task.modelIndex())
    }

    PlasmaExtras.MenuItem {
        separator: true
    }

    PlasmaExtras.MenuItem {
        visible: menu.task.hasPlayer
        text: menu.task.keepExpanded ? i18n("Auto-hide Widget") : i18n("Keep Widget Expanded")
        icon: menu.task.keepExpanded ? "view-restore" : "view-fullscreen"
        onClicked: menu.task.dock.toggleInList("expandedPlayers", menu.task.launcherKey)
    }

    PlasmaExtras.MenuItem {
        visible: !menu.task.model.IsStartup
        text: menu.task.model.HasLauncher ? i18n("Remove from Dock") : i18n("Keep in Dock")
        icon: menu.task.model.HasLauncher ? "list-remove" : "starred"
        onClicked: {
            if (menu.task.model.HasLauncher) {
                menu.tasksModel.requestRemoveLauncher(menu.task.model.LauncherUrlWithoutIcon);
            } else {
                menu.tasksModel.requestAddLauncher(menu.task.model.LauncherUrl);
            }
        }
    }

    PlasmaExtras.MenuItem {
        visible: menu.task.running
        separator: true
    }

    PlasmaExtras.MenuItem {
        visible: menu.task.running
        text: i18n("Quit")
        icon: "application-exit"
        onClicked: menu.tasksModel.requestClose(menu.task.modelIndex())
    }
}
