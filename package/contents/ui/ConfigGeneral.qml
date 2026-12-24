import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property alias cfg_windowTitles: windowTitles.checked
    property alias cfg_magnification: magnification.checked
    property alias cfg_badges: badges.checked
    property alias cfg_windowPreviews: windowPreviews.checked
    property alias cfg_mediaControls: mediaControls.checked
    property alias cfg_menuShortcuts: menuShortcuts.checked
    property alias cfg_currentScreenOnly: currentScreenOnly.checked
    property alias cfg_currentDesktopOnly: currentDesktopOnly.checked

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: windowTitles
            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.taskmanager", "@title:group for configuration dialog page", "Appearance") + ":"
            text: i18n("Separate windows and show their titles")
        }

        QQC2.CheckBox {
            id: magnification
            text: i18n("Magnify icons near the pointer")
        }

        QQC2.CheckBox {
            id: badges
            text: i18n("Unread counts and progress on icons")
        }

        QQC2.CheckBox {
            id: windowPreviews
            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.taskmanager", "@title:group for configuration dialog page", "Behavior") + ":"
            text: i18ndc("plasma_applet_org.kde.plasma.taskmanager", "@option:check section General", "Show small window previews when hovering over tasks")
        }

        QQC2.CheckBox {
            id: mediaControls
            text: i18n("Album art and media controls")
        }

        QQC2.CheckBox {
            id: menuShortcuts
            text: i18n("App actions, recent files, and places in the menu")
        }

        QQC2.CheckBox {
            id: currentScreenOnly
            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.taskmanager", "@label for checkbox group, completes sentence like: … from current screen", "Show only tasks:")
            text: i18ndc("plasma_applet_org.kde.plasma.taskmanager", "@option:check completes sentence: show only tasks", "From the current screen")
        }

        QQC2.CheckBox {
            id: currentDesktopOnly
            text: i18ndc("plasma_applet_org.kde.plasma.taskmanager", "@option:check completes sentence: show only tasks", "From the current desktop")
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            text: i18n("Icon size, position, auto-hide, and floating belong to the panel: right-click it and enter edit mode.")
            wrapMode: Text.Wrap
            opacity: 0.7
        }
    }
}
