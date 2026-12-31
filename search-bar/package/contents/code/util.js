.pragma library

function shellQuote(s) {
    return "'" + String(s).replace(/'/g, "'\\''") + "'"
}

// Returns a shell word for a path, expanding a leading "~" to "$HOME".
function expandHome(path) {
    path = String(path || "").trim()
    if (path === "" || path === "~") {
        return '"$HOME"'
    }
    if (path.startsWith("~/")) {
        return '"$HOME"/' + shellQuote(path.slice(2))
    }
    return shellQuote(path)
}

// Subsequence match: every character of pattern must appear in text in order.
// Returns -1 when not matching, otherwise a score (higher is better) that favours
// contiguous runs, matches at word starts and matches near the beginning.
function fuzzyScore(pattern, text) {
    pattern = String(pattern).toLowerCase()
    const lower = String(text).toLowerCase()
    if (pattern.length === 0) {
        return 0
    }
    const direct = lower.indexOf(pattern)
    if (direct >= 0) {
        return 1000 - direct + (direct === 0 || /[\s\/._-]/.test(lower[direct - 1]) ? 200 : 0)
    }
    let score = 0
    let last = -2
    let pos = 0
    for (let i = 0; i < pattern.length; ++i) {
        const found = lower.indexOf(pattern[i], pos)
        if (found < 0) {
            return -1
        }
        if (found === last + 1) {
            score += 10
        }
        if (found === 0 || /[\s\/._-]/.test(lower[found - 1])) {
            score += 8
        }
        score -= Math.min(found - pos, 10)
        last = found
        pos = found + 1
    }
    return Math.max(score, 1)
}

// Returns the remainder of the first entry in `list` (newest/most relevant
// first) that starts with `text` (case-insensitive), or "" when none matches.
// Used for inline "ghost text" suggestions, e.g. shell/fish-style command prediction.
function prefixSuggestion(list, text) {
    if (!text) {
        return ""
    }
    const lower = String(text).toLowerCase()
    for (const item of (list || [])) {
        const s = String(item)
        if (s.length > text.length && s.toLowerCase().startsWith(lower)) {
            return s.slice(text.length)
        }
    }
    return ""
}

// file:// URL for an absolute local path; every segment is percent-encoded, so
// names containing "#", "?", "%" or spaces open correctly.
function fileUrl(path) {
    return "file://" + String(path).split("/").map(encodeURIComponent).join("/")
}

// Wraps a /bin/sh command line so that it runs fully detached from plasmashell:
// in its own session and, when the systemd user manager is reachable, in its own
// transient scope under app.slice (like applications started by KRunner/Kickoff).
// Otherwise it would stay in plasmashell's cgroup and be killed when plasmashell
// restarts. Output is discarded; the returned line itself finishes immediately.
function detachedCommand(line) {
    const q = shellQuote(line)
    // The user manager is probed first: `systemd-run --scope` returns the command's own
    // exit code, so a failure cannot be retried afterwards without running it twice.
    return 'if command -v systemd-run >/dev/null 2>&1 && timeout 2 systemctl --user show-environment >/dev/null 2>&1; then '
        + 'setsid -f systemd-run --user --scope --quiet --collect --slice=app.slice -- /bin/sh -c ' + q + '; '
        + 'else setsid -f /bin/sh -c ' + q + '; fi >/dev/null 2>&1 </dev/null'
}

function escapeHtml(s) {
    return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")
}

// Returns rich text with the characters matching `pattern` in bold.
// A contiguous match is preferred, otherwise the fuzzy subsequence is marked.
function highlight(text, pattern) {
    text = String(text)
    pattern = String(pattern || "").trim()
    if (pattern.length === 0) {
        return escapeHtml(text)
    }
    // Lower-cased per character, keeping characters whose lower case has a different
    // length (e.g. "İ"), so that match positions stay valid for the original text.
    const lower = Array.from(text).map(c => {
        const l = c.toLowerCase()
        return l.length === c.length ? l : c
    }).join("")
    const p = pattern.toLowerCase()
    const direct = lower.indexOf(p)
    if (direct >= 0) {
        return escapeHtml(text.slice(0, direct))
            + "<b>" + escapeHtml(text.slice(direct, direct + p.length)) + "</b>"
            + escapeHtml(text.slice(direct + p.length))
    }
    let out = ""
    let pos = 0
    for (let i = 0; i < text.length; ++i) {
        if (pos < p.length && lower[i] === p[pos]) {
            out += "<b>" + escapeHtml(text[i]) + "</b>"
            ++pos
        } else {
            out += escapeHtml(text[i])
        }
    }
    return pos === p.length ? out : escapeHtml(text)
}

// ---- global shortcut of several instances ----------------------------------
// A global shortcut works for one widget only. When one Search Bar is placed on
// every screen's panel, the same key on two of them makes both panels request
// keyboard focus at once; the loser keeps a focused-looking field that receives
// no keys. These helpers read the Plasma config files (passed as text).

// Search Bar instances in plasma-org.kde.plasma.desktop-appletsrc:
// [{ id: <applet id>, initialized: <shortcutInitialized=true> }], sorted by id.
function searchBarInstances(appletsrc, pluginId) {
    const plugins = {}
    const initialized = {}
    let current = null
    for (const raw of String(appletsrc || "").split("\n")) {
        const line = raw.trim()
        if (line.startsWith("[")) {
            // "[Containments][761][Applets][792]" or "...[Applets][792][Configuration][General]"
            const ids = line.match(/\[Applets\]\[(\d+)\]/g)
            const own = ids ? Number(ids[ids.length - 1].match(/\d+/)[0]) : null
            // Only the applet group itself and its own configuration groups (not nested applets)
            const tail = ids ? line.slice(line.lastIndexOf(ids[ids.length - 1]) + ids[ids.length - 1].length) : ""
            current = own !== null && (tail === "" || tail.startsWith("[Configuration]"))
                ? { id: own, isGroup: tail === "" } : null
            continue
        }
        if (!current) continue
        if (current.isGroup && line.startsWith("plugin=")) {
            plugins[current.id] = line.slice(7)
        } else if (!current.isGroup && line === "shortcutInitialized=true") {
            initialized[current.id] = true
        }
    }
    return Object.keys(plugins)
        .filter(id => plugins[id] === pluginId)
        .map(id => ({ id: Number(id), initialized: !!initialized[id] }))
        .sort((a, b) => a.id - b.id)
}

// Keys of the "activate widget <id>" actions in the [plasmashell] group of
// kglobalshortcutsrc: { <applet id>: ["Ctrl+K", ...] } (only ids with a key).
function widgetShortcuts(shortcutsrc) {
    const result = {}
    let inShell = false
    for (const raw of String(shortcutsrc || "").split("\n")) {
        const line = raw.trim()
        if (line.startsWith("[")) {
            inShell = line === "[plasmashell]"
            continue
        }
        const m = inShell && line.match(/^activate widget (\d+)=([^,]*),/)
        if (!m) continue
        const keys = m[2].split("\t").filter(k => k.length > 0 && k !== "none")
        if (keys.length > 0) result[Number(m[1])] = keys
    }
    return result
}

// What instance `ownId` should do with its global shortcut:
//  "assign" - set the default key (first start, nobody else has it, and no older
//             instance is waiting to take it);
//  "clear"  - remove its key, an older instance (lower id) already has the same one;
//  "none"   - leave it as it is.
function shortcutPlan(instances, shortcuts, ownId, initialized, defaultKey) {
    const own = shortcuts[ownId] || []
    const others = (instances || []).filter(i => i.id !== ownId)
    const keysOf = i => shortcuts[i.id] || []
    if (own.some(k => others.some(i => i.id < ownId && keysOf(i).indexOf(k) >= 0))) {
        return "clear"
    }
    if (initialized || own.length > 0) return "none"
    if (others.some(i => keysOf(i).indexOf(defaultKey) >= 0)) return "none"
    if (others.some(i => i.id < ownId && !i.initialized)) return "none"
    return "assign"
}
