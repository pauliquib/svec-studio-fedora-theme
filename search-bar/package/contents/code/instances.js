.pragma library

// All Search Bar widgets of this plasmashell (one per panel). Only one of them can hold the
// global shortcut, so it hands the shortcut over to the one on the browser's screen.
const all = []

function add(widget) {
    if (all.indexOf(widget) < 0) all.push(widget)
    return all.length
}

function remove(widget) {
    const i = all.indexOf(widget)
    if (i >= 0) all.splice(i, 1)
}

function shortcutTarget(fallback) {
    if (fallback.active) return fallback
    return all.find(w => w.active) || all.find(w => w.browserContext) || fallback
}
