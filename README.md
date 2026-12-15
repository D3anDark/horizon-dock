# Singularity Dock for KDE Plasma

A Plasma 6 panel widget that looks and behaves like the dock of
[Singularity Desktop](https://github.com/singularityos-lab/singularity-desktop):

- app icons in rounded tiles, one dot under running apps, a brighter dot and tile for the active one
- media widget: a playing MPRIS app (Spotify, Elisa, a browser tab) gets its album art in place of the
  icon, with the app icon as a badge, and previous / play-pause / next controls that slide out on hover;
  "Keep Widget Expanded" in the right-click menu keeps them open
- files, folders and links dropped on the dock stay pinned after a separator; images show as framed photos
- drop a `.desktop` file to pin an app, right-click to pin, unpin, open a new window or quit

## Install

```sh
kpackagetool6 -t Plasma/Applet -i package     # update: -u package, remove: -r io.github.d3andark.singularitydock
```

Then add "Singularity Dock" to a panel in place of the Task Manager. For the Singularity look, set the
panel to Floating, Width: Fit content, and height about 76 px (icons are 48 px at that height; the dock
scales with the panel).

## Test the media widget without a player

```sh
tests/fake-mpris.py org.kde.kwrite file:///path/to/cover.jpg
```

registers a fake MPRIS player that belongs to KWrite; pin KWrite to see the widget.
