#!/bin/sh
# Keeps the installed dock in step with this git clone's upstream, once a day, through a systemd user timer.
# Usage: autoupdate.sh on | off | run
set -eu

root=$(cd "$(dirname "$0")" && pwd)
units=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
name=horizon-dock-update

case ${1:-} in
on)
    git -C "$root" rev-parse --verify --quiet '@{upstream}' >/dev/null || {
        echo "This clone has no upstream branch to update from." >&2
        exit 1
    }
    mkdir -p "$units"
    cat >"$units/$name.service" <<EOF
[Unit]
Description=Update Horizon Dock

[Service]
Type=oneshot
ExecStart="$root/autoupdate.sh" run
TimeoutStartSec=5min
EOF
    cat >"$units/$name.timer" <<EOF
[Unit]
Description=Update Horizon Dock daily

[Timer]
OnCalendar=daily
RandomizedDelaySec=1h
Persistent=true

[Install]
WantedBy=timers.target
EOF
    systemctl --user daemon-reload
    systemctl --user enable --now "$name.timer"
    ;;
off)
    systemctl --user disable --now "$name.timer"
    rm -f "$units/$name.service" "$units/$name.timer"
    systemctl --user daemon-reload
    ;;
run)
    # Fast-forward only: local commits or edits in the way stop the update instead of being lost.
    git -C "$root" pull --ff-only --quiet
    # Remembered only after a successful install, so a failed one is tried again.
    package=$(git -C "$root" rev-parse HEAD:package)
    if [ "$(git -C "$root" config --local horizondock.installed || true)" = "$package" ]; then
        exit 0
    fi
    kpackagetool6 -t Plasma/Applet -u "$root/package"
    git -C "$root" config --local horizondock.installed "$package"
    echo "Updated. Plasma loads the new version at the next login."
    ;;
*)
    sed -n '3s/^# //p' "$0" >&2
    exit 2
    ;;
esac
