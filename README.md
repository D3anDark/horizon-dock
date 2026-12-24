# Horizon Dock for KDE Plasma

A Plasma 6 panel widget that looks and behaves like the dock of
[Singularity Desktop](https://github.com/singularityos-lab/singularity-desktop):

- app icons in rounded tiles, a dot on running apps, a longer mark and a lit tile for the active one
- media widget: a playing MPRIS app (Spotify, Elisa, a browser tab) gets its album art in place of the
  icon, with the app icon as a badge, and previous / play-pause / next controls that slide out on hover;
  "Keep Widget Expanded" in the right-click menu keeps them open
- files, folders and links dropped on the dock stay pinned after a separator; images show as framed photos
- drop a `.desktop` file to pin an app; drag icons to reorder them
- unread counts and progress on app icons (Discord, Telegram, browsers, file copies), live window previews on hover
- right-click menu with app actions, recent files, places, pin and unpin, pause and resume, quit; hold Shift
  for Force Quit
- the mouse wheel over an app switches between its windows
- a pinned folder shows its newest photos and opens as a grid

## Install

Needs Plasma 6.8 or newer.

```sh
kpackagetool6 -t Plasma/Applet -i package     # update: -u package, remove: -r io.github.d3andark.horizondock
```

Then add "Horizon Dock" to a panel in place of the Task Manager. For the Singularity look, set the
panel to Floating, Width: Fit content, and height about 76 px (icons are 48 px at that height; the dock
scales with the panel).

## Automatic updates

Install from a git clone that you keep, then:

```sh
./autoupdate.sh on      # off: stop, run: update now
```

A systemd user timer pulls the clone once a day and upgrades the widget when the package changed. Plasma loads the
new version at the next login. The timer installs whatever the clone's upstream branch holds, so clone only a
source you trust.

## Settings

Right-click an app and choose the settings entry: window titles, icon magnification, unread counts, window
previews, media controls, app actions in the menu, only windows from the current screen or desktop. Position,
icon size, alignment, floating and auto-hide belong to the panel: right-click it and enter edit mode.

Unread counts reuse the library of Plasma's own Task Manager, loaded through the small `qmldir` files in
`contents/ui/backend/`. It is not a public interface: if a Plasma update moves it, the counts disappear and the
rest of the dock keeps working.

## Translations

Most strings come from the translations Plasma already ships. `po/` holds only the ones KDE does not have, one
file per language. The compiled `.mo` files are committed, so installing needs no build step. After editing `po/pl.po`:

```sh
msgfmt --check -o package/contents/locale/pl/LC_MESSAGES/plasma_applet_io.github.d3andark.horizondock.mo po/pl.po
```

## Tests

```sh
tests/check.py     # needs node and the Polish KDE translations
```

## Test the media widget without a player

```sh
tests/fake-mpris.py org.kde.kwrite file:///path/to/cover.jpg
```

registers a fake MPRIS player that belongs to KWrite; pin KWrite to see the widget.

## License

GPL-3.0-or-later, see `LICENSE`.
