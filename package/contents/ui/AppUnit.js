.pragma library

// D-Bus object path of a systemd unit back to the unit's name.
function nameFromPath(path) {
    return path.split("/").pop().replace(/_([0-9a-f]{2})/g, (match, hex) => String.fromCharCode(parseInt(hex, 16)));
}

// An app started from a terminal lives in the terminal's unit, so pausing or killing
// that unit would hit the terminal. True only when the unit was made for this app:
// app-[LAUNCHER-]ID@RANDOM.service, app-[LAUNCHER-]ID-RANDOM.scope and the like.
function belongsTo(unit, appId) {
    const id = appId.replace(/\.desktop$/, "").replace(/^.*[\/:]/, "");
    const match = /^app-(.+)\.(service|scope)$/.exec(unit);
    if (!match || id === "") {
        return false;
    }
    const escaped = id.replace(/-/g, "\\x2d");
    const parts = match[1].replace(/@.*$/, "").split("-");
    return parts.slice(0, 2).includes(escaped);
}
