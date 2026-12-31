// Unit tests for package/contents/code/util.js
import { test, describe } from "node:test";
import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { readFileSync, writeFileSync, chmodSync, mkdirSync } from "node:fs";
import { join } from "node:path";
import { loadQmlLibrary, makeTempDir, waitForFile } from "./helpers.mjs";

const Util = loadQmlLibrary("util.js");

// Runs a /bin/sh command line with a minimal, controlled environment.
function sh(line, env = {}) {
    return execFileSync("/bin/sh", ["-c", line], {
        encoding: "utf8",
        env: { PATH: process.env.PATH, ...env },
    });
}

const NASTY = [
    "",
    "plain",
    "with space",
    "it's",
    "''",
    "'",
    "a\"b",
    "back\\slash\\",
    "$HOME `id` $(id) ${x}",
    "line1\nline2\n",
    "\ttab",
    "glob * ? [a-z]",
    "-n",
    "semi; rm -rf /nonexistent && echo pwned | cat",
    "unicode: příliš žluťoučký kůň 🐎",
    "#comment",
    "~",
    "!event",
];

describe("shellQuote", () => {
    test("wraps in single quotes", () => {
        assert.equal(Util.shellQuote("abc"), "'abc'");
        assert.equal(Util.shellQuote(""), "''");
    });

    test("escapes embedded single quotes", () => {
        assert.equal(Util.shellQuote("it's"), "'it'\\''s'");
    });

    test("converts non-strings", () => {
        assert.equal(Util.shellQuote(42), "'42'");
        assert.equal(Util.shellQuote(null), "'null'");
    });

    test("round-trips through a real /bin/sh unchanged", () => {
        for (const s of NASTY) {
            assert.equal(sh("printf %s " + Util.shellQuote(s)), s, JSON.stringify(s));
        }
    });

    test("stays a single word for the shell", () => {
        for (const s of NASTY) {
            assert.equal(sh('set -- ' + Util.shellQuote(s) + '; printf %s "$#"'), "1", JSON.stringify(s));
        }
    });
});

describe("expandHome", () => {
    const HOME = "/home/test user";

    test("empty and ~ are the home directory", () => {
        for (const p of ["", "~", "  ~  ", null, undefined]) {
            assert.equal(Util.expandHome(p), '"$HOME"');
            assert.equal(sh("printf %s " + Util.expandHome(p), { HOME }), HOME);
        }
    });

    test("~/path expands, the rest stays quoted", () => {
        assert.equal(Util.expandHome("~/Do cs/it's"), '"$HOME"/' + "'Do cs/it'\\''s'");
        assert.equal(sh("printf %s " + Util.expandHome("~/Do cs/$x"), { HOME }), HOME + "/Do cs/$x");
    });

    test("other paths are not expanded", () => {
        assert.equal(sh("printf %s " + Util.expandHome("/tmp/~/a b")), "/tmp/~/a b");
        assert.equal(sh("printf %s " + Util.expandHome("~other/x")), "~other/x");
        assert.equal(sh("printf %s " + Util.expandHome("rel/$HOME")), "rel/$HOME");
    });
});

describe("fuzzyScore", () => {
    test("non-matching returns -1, empty pattern 0", () => {
        assert.equal(Util.fuzzyScore("xyz", "firefox"), -1);
        assert.equal(Util.fuzzyScore("ffx", "fox"), -1);
        assert.equal(Util.fuzzyScore("", "anything"), 0);
    });

    test("is case-insensitive", () => {
        assert.equal(Util.fuzzyScore("FIRE", "firefox"), Util.fuzzyScore("fire", "FireFox"));
        assert.ok(Util.fuzzyScore("FF", "firefox") > 0);
    });

    test("subsequence matches are positive", () => {
        assert.ok(Util.fuzzyScore("ffx", "firefox") >= 1);
        assert.ok(Util.fuzzyScore("gst", "git status") >= 1);
    });

    test("ordering: prefix > word start > inner substring > subsequence", () => {
        const prefix = Util.fuzzyScore("read", "readme.md");
        const wordStart = Util.fuzzyScore("read", "docs/readme.md");
        const inner = Util.fuzzyScore("read", "unreadable");
        const subseq = Util.fuzzyScore("read", "r_e_a_d");
        assert.ok(prefix > wordStart, `${prefix} > ${wordStart}`);
        assert.ok(wordStart > inner, `${wordStart} > ${inner}`);
        assert.ok(inner > subseq, `${inner} > ${subseq}`);
    });

    test("earlier substring beats later one", () => {
        assert.ok(Util.fuzzyScore("fox", "xfox") > Util.fuzzyScore("fox", "xxxxxxfox"));
    });

    test("contiguous / word-start subsequence beats scattered one", () => {
        const wordStarts = Util.fuzzyScore("gs", "git-status");
        const scattered = Util.fuzzyScore("gs", "aagaaaaaaaaaas");
        assert.ok(wordStarts > scattered, `${wordStarts} > ${scattered}`);
    });

    test("sorting a list puts the best matches first", () => {
        const items = ["unreadable", "readme.md", "r-e-a-d", "docs/readme.md", "nothing"];
        const ranked = items
            .map(t => ({ t, s: Util.fuzzyScore("read", t) }))
            .filter(x => x.s >= 0)
            .sort((a, b) => b.s - a.s)
            .map(x => x.t);
        assert.deepEqual(ranked, ["readme.md", "docs/readme.md", "unreadable", "r-e-a-d"]);
    });
});

describe("prefixSuggestion", () => {
    const list = ["git status", "git stash pop", "Grep -r foo", "ls"];

    test("returns the rest of the first (newest) match", () => {
        assert.equal(Util.prefixSuggestion(list, "git s"), "tatus");
        assert.equal(Util.prefixSuggestion(list, "git sta"), "tus");
        assert.equal(Util.prefixSuggestion(list, "git stas"), "h pop");
    });

    test("is case-insensitive and keeps the stored casing of the rest", () => {
        assert.equal(Util.prefixSuggestion(list, "grep"), " -r foo");
        assert.equal(Util.prefixSuggestion(["Firefox"], "fire"), "fox");
    });

    test("no suggestion for exact, unknown or empty input", () => {
        assert.equal(Util.prefixSuggestion(list, "ls"), "");
        assert.equal(Util.prefixSuggestion(list, "xyz"), "");
        assert.equal(Util.prefixSuggestion(list, ""), "");
        assert.equal(Util.prefixSuggestion(null, "git"), "");
        assert.equal(Util.prefixSuggestion(undefined, "git"), "");
    });
});

describe("highlight / escapeHtml", () => {
    test("escapes HTML", () => {
        assert.equal(Util.escapeHtml(`<a href="x">&</a>`), "&lt;a href=&quot;x&quot;&gt;&amp;&lt;/a&gt;");
    });

    test("empty pattern returns only escaped text", () => {
        assert.equal(Util.highlight("<b>x</b>", ""), "&lt;b&gt;x&lt;/b&gt;");
        assert.equal(Util.highlight("a & b", "   "), "a &amp; b");
        assert.equal(Util.highlight("abc", undefined), "abc");
    });

    test("contiguous match is bold, case-insensitive, original casing kept", () => {
        assert.equal(Util.highlight("FireFox", "fox"), "Fire<b>Fox</b>");
        assert.equal(Util.highlight("readme", "read"), "<b>read</b>me");
        assert.equal(Util.highlight("x readme", " read "), "x <b>read</b>me");
    });

    test("text around and inside the match is escaped", () => {
        assert.equal(Util.highlight("<a&b>", "&b"), "&lt;a<b>&amp;b</b>&gt;");
        assert.equal(Util.highlight('"q" <x>', "<x>"), "&quot;q&quot; <b>&lt;x&gt;</b>");
    });

    test("fuzzy subsequence marks each matched character", () => {
        assert.equal(Util.highlight("git status", "gst"), "<b>g</b>it <b>s</b><b>t</b>atus");
        assert.equal(Util.highlight("x<yb", "x<b"), "<b>x</b><b>&lt;</b>y<b>b</b>");
        assert.equal(Util.highlight("a<x>b", "ab"), "<b>a</b>&lt;x&gt;<b>b</b>");
    });

    test("no match returns escaped text without bold", () => {
        assert.equal(Util.highlight("a<b>", "zz"), "a&lt;b&gt;");
    });

    // The systemd user manager is probed before systemd-run is used; when it is not
    // reachable (no user manager, sandbox, ...) the command must still start via setsid.
    // Simulated with fake failing systemctl/systemd-run first in PATH; the real systemd is not touched.
    test("still runs the command when the systemd user manager is unreachable", async () => {
        const { dir, cleanup } = makeTempDir();
        try {
            const bin = join(dir, "bin");
            mkdirSync(bin);
            for (const tool of ["systemd-run", "systemctl"]) {
                writeFileSync(join(bin, tool), "#!/bin/sh\necho 'Failed to connect to bus' >&2\nexit 1\n");
                chmodSync(join(bin, tool), 0o755);
            }
            const marker = join(dir, "marker");
            spawnSync("/bin/sh", ["-c", Util.detachedCommand("touch " + Util.shellQuote(marker))], {
                env: { PATH: bin + ":" + process.env.PATH, XDG_RUNTIME_DIR: process.env.XDG_RUNTIME_DIR },
            });
            assert.ok(await waitForFile(marker, 1500), "command was never started");
        } finally {
            cleanup();
        }
    });
});

test("util.js exports the functions the QML code uses", () => {
    for (const f of ["shellQuote", "expandHome", "fuzzyScore", "prefixSuggestion", "fileUrl",
                     "detachedCommand", "escapeHtml", "highlight",
                     "searchBarInstances", "widgetShortcuts", "shortcutPlan"]) {
        assert.equal(typeof Util[f], "function", f);
    }
});

test("highlight keeps match positions when lower-casing changes length (İ)", () => {
    assert.equal(Util.highlight("İstanbul x", "x"), "İstanbul <b>x</b>");
    assert.equal(Util.highlight("İstanbul", "stan"), "İ<b>stan</b>bul");
    assert.equal(Util.highlight("Dokumenty", "dok"), "<b>Dok</b>umenty");
});

describe("global shortcut of several instances", () => {
    // values from the QML library live in another vm realm
    const plain = v => JSON.parse(JSON.stringify(v));
    const APPLETSRC = [
        "[Containments][658]", "plugin=org.kde.panel", "",
        "[Containments][658][Applets][738]", "immutability=1", "plugin=org.psvec.searchbar", "",
        "[Containments][658][Applets][738][Configuration][General]", "shortcutInitialized=true", "",
        "[Containments][658][Applets][740]", "plugin=org.kde.plasma.pager", "",
        "[Containments][761][Applets][764]", "plugin=org.kde.plasma.systemtray", "",
        "[Containments][761][Applets][764][Applets][765]", "plugin=org.kde.kdeconnect", "",
        "[Containments][761][Applets][792]", "plugin=org.psvec.searchbar", "",
        "[Containments][761][Applets][792][Configuration][General]", "fieldWidth=20", "",
    ].join("\n");
    const SHORTCUTSRC = [
        "[kwin]", "activate widget 999=Ctrl+K,none,Not plasmashell", "",
        "[plasmashell]",
        "activate widget 726=Ctrl+K,none,Activate Search Bar Widget",
        "activate widget 738=Ctrl+K,none,Activate Search Bar Widget",
        "activate widget 740=none,none,Activate Pager Widget",
        "activate widget 792=Meta+S\tCtrl+K,none,Activate Search Bar Widget",
        "",
    ].join("\n");

    test("searchBarInstances finds only Search Bar applets and their flag", () => {
        assert.deepEqual(plain(Util.searchBarInstances(APPLETSRC, "org.psvec.searchbar")),
                         [{ id: 738, initialized: true }, { id: 792, initialized: false }]);
        assert.deepEqual(plain(Util.searchBarInstances("", "org.psvec.searchbar")), []);
    });

    test("widgetShortcuts reads only [plasmashell] and skips empty keys", () => {
        assert.deepEqual(plain(Util.widgetShortcuts(SHORTCUTSRC)),
                         { 726: ["Ctrl+K"], 738: ["Ctrl+K"], 792: ["Meta+S", "Ctrl+K"] });
    });

    test("shortcutPlan: a duplicate of an older instance is cleared, stale ids are ignored", () => {
        const inst = Util.searchBarInstances(APPLETSRC, "org.psvec.searchbar");
        const sc = Util.widgetShortcuts(SHORTCUTSRC);
        assert.equal(Util.shortcutPlan(inst, sc, 738, true, "Ctrl+K"), "none");
        assert.equal(Util.shortcutPlan(inst, sc, 792, false, "Ctrl+K"), "clear");
        assert.equal(Util.shortcutPlan(inst, sc, 792, true, "Ctrl+K"), "clear");
    });

    test("shortcutPlan: the default key is assigned once, to one instance", () => {
        const two = [{ id: 10, initialized: false }, { id: 20, initialized: false }];
        // first start of two instances at once: only the older one takes it
        assert.equal(Util.shortcutPlan(two, {}, 10, false, "Ctrl+K"), "assign");
        assert.equal(Util.shortcutPlan(two, {}, 20, false, "Ctrl+K"), "none");
        // a second instance added later does not take a key another one has
        assert.equal(Util.shortcutPlan(two, { 10: ["Ctrl+K"] }, 20, false, "Ctrl+K"), "none");
        // single instance, first start
        assert.equal(Util.shortcutPlan([{ id: 5, initialized: false }], {}, 5, false, "Ctrl+K"), "assign");
        // already initialized (user removed the key on purpose): nothing happens
        assert.equal(Util.shortcutPlan([{ id: 5, initialized: true }], {}, 5, true, "Ctrl+K"), "none");
        // own key kept, different keys on different instances are fine
        assert.equal(Util.shortcutPlan(two, { 10: ["Ctrl+K"], 20: ["Meta+S"] }, 20, true, "Ctrl+K"), "none");
    });
});
