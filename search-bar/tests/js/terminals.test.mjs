// Unit tests for package/contents/code/terminals.js
import { test, describe, before, after } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { readFileSync, writeFileSync, chmodSync, mkdirSync, existsSync } from "node:fs";
import { join } from "node:path";
import { loadQmlLibrary, plain, makeTempDir } from "./helpers.mjs";

const T = loadQmlLibrary("terminals.js");
const Q = s => T.shellQuote(s);

// A sandbox HOME with a fake `sudo` and `pkexec` (they just run their arguments),
// so the generated command lines can be executed for real without privileges.
let tmp;
let home;
let bin;
before(() => {
    tmp = makeTempDir();
    home = join(tmp.dir, "home dir");
    bin = join(tmp.dir, "bin");
    mkdirSync(join(home, "my dir", "it's"), { recursive: true });
    mkdirSync(bin);
    for (const name of ["sudo", "pkexec"]) {
        writeFileSync(join(bin, name), `#!/bin/sh\nprintf '%s\\n' ${name} >> "$HOME/privileged.log"\nexec "$@"\n`);
        chmodSync(join(bin, name), 0o755);
    }
});
after(() => tmp.cleanup());

// Executes a generated command line like core.exec does (/bin/sh -c) in the sandbox.
function run(line, env = {}) {
    return spawnSync("/bin/sh", ["-c", line], {
        encoding: "utf8",
        input: "", // an interactive shell started by keepOpen sees EOF and exits
        timeout: 10000,
        env: { PATH: bin + ":" + process.env.PATH, HOME: home, SHELL: "/bin/sh", ...env },
    });
}

describe("terminal table", () => {
    test("every entry has value/text and, except custom, bin/exec", () => {
        const values = new Set();
        for (const t of plain(T.list)) {
            assert.ok(t.value && t.text, JSON.stringify(t));
            assert.ok(!values.has(t.value), "duplicate " + t.value);
            values.add(t.value);
            if (t.value !== "custom") {
                assert.ok(t.bin && t.exec.startsWith(t.bin), JSON.stringify(t));
            }
        }
        assert.ok(values.has("konsole") && values.has("custom"));
    });

    test("find falls back to the first entry (Konsole)", () => {
        assert.equal(T.find("kitty").bin, "kitty");
        assert.equal(T.find("no-such-terminal").value, "konsole");
    });

    test("label", () => {
        assert.equal(T.label("gnome-terminal", ""), "GNOME Terminal");
        assert.equal(T.label("custom", "  myterm --flag -e "), "myterm");
        assert.equal(T.label("custom", "   "), "terminál");
    });
});

describe("cdPrefix", () => {
    test("empty or ~ is the home directory", () => {
        for (const w of ["", "~", " ~ ", undefined, null]) {
            assert.equal(T.cdPrefix(w), 'cd "$HOME"');
        }
    });

    test("~/dir and absolute dirs fall back to $HOME", () => {
        assert.equal(T.cdPrefix("~/my dir"), `cd "$HOME"/'my dir' 2>/dev/null || cd "$HOME"`);
        assert.equal(T.cdPrefix("/a b"), `cd '/a b' 2>/dev/null || cd "$HOME"`);
    });

    test("executes: changes into the directory, or $HOME when it does not exist", () => {
        const pwd = w => run(T.cdPrefix(w) + " && pwd").stdout.trim();
        assert.equal(pwd(""), home);
        assert.equal(pwd("~/my dir"), join(home, "my dir"));
        assert.equal(pwd("~/my dir/it's"), join(home, "my dir", "it's"));
        assert.equal(pwd(join(home, "my dir")), join(home, "my dir"));
        assert.equal(pwd("~/does not exist"), home);
        assert.equal(pwd("/does/not/exist"), home);
    });
});

describe("buildCommand", () => {
    const SH = '"${SHELL:-/bin/sh}" -c ';

    test("command for the common terminals", () => {
        const cases = {
            "konsole": "konsole -e ",
            "kitty": "kitty ",
            "alacritty": "alacritty -e ",
            "wezterm": "wezterm start -- ",
            "foot": "foot ",
            "ghostty": "ghostty -e ",
            "gnome-terminal": "gnome-terminal -- ",
            "ptyxis": "ptyxis -- ",
            "xfce4-terminal": "xfce4-terminal -x ",
            "xterm": "xterm -e ",
        };
        for (const [value, exec] of Object.entries(cases)) {
            assert.equal(T.buildCommand(value, "", "git status", { keepOpen: false }),
                         'cd "$HOME" && exec ' + exec + SH + Q("git status"), value);
        }
    });

    test("is not wrapped in setsid (the caller detaches it)", () => {
        const c = T.buildCommand("konsole", "", "ls", { keepOpen: true, sudo: true, workdir: "/x" });
        assert.ok(!c.includes("setsid"), c);
    });

    test("empty command opens an empty terminal (or a root shell)", () => {
        assert.equal(T.buildCommand("kitty", "", ""), 'cd "$HOME" && exec kitty');
        assert.equal(T.buildCommand("konsole", "", "", { sudo: true }), 'cd "$HOME" && exec konsole -e sudo -i');
        assert.equal(T.buildCommand("custom", " myterm -e ", ""), 'cd "$HOME" && exec myterm');
    });

    test("custom terminal; empty custom terminal gives an empty line", () => {
        assert.equal(T.buildCommand("custom", "  myterm --hold -e  ", "top", {}),
                     'cd "$HOME" && exec myterm --hold -e ' + SH + Q("top"));
        assert.equal(T.buildCommand("custom", "   ", "top", {}), "");
        assert.equal(T.buildCommand("custom", "", "", {}), "");
    });

    test("keepOpen appends an interactive shell on its own line", () => {
        const c = T.buildCommand("konsole", "", "ls # comment", { keepOpen: true });
        assert.equal(c, 'cd "$HOME" && exec konsole -e ' + SH + Q('ls # comment\nexec "$SHELL"'));
    });

    test("sudo prefixes the command", () => {
        const c = T.buildCommand("konsole", "", "dnf upgrade", { sudo: true });
        assert.ok(c.endsWith(SH + Q("sudo dnf upgrade")), c);
    });

    test("workdir with spaces and ~", () => {
        const c = T.buildCommand("konsole", "", "ls", { workdir: "~/my dir" });
        assert.ok(c.startsWith(`cd "$HOME"/'my dir' 2>/dev/null || cd "$HOME" && exec konsole -e `), c);
    });

    // Executed for real with the custom terminal "env", which simply runs the program.
    test("executes: workdir, quoting, keepOpen and sudo", () => {
        const out = join(home, "out.txt");
        const command = `printf '%s|%s\\n' "$(pwd)" 'it'"'"'s $HOME' > ${Q(out)}; echo done >> ${Q(out)}`;
        const r = run(T.buildCommand("custom", "env", command, { workdir: "~/my dir", keepOpen: true, sudo: true }));
        assert.equal(r.status, 0, r.stderr);
        assert.equal(readFileSync(out, "utf8"), join(home, "my dir") + "|it's $HOME\ndone\n");
        assert.equal(readFileSync(join(home, "privileged.log"), "utf8"), "sudo\n");
    });

    test("executes: keepOpen continues in an interactive shell after the command", () => {
        // SHELL is a script that records it was started
        const fakeShell = join(bin, "fake-shell");
        writeFileSync(fakeShell, `#!/bin/sh\nif [ "$1" = "-c" ]; then exec /bin/sh "$@"; fi\necho interactive > "$HOME/shell.log"\n`);
        chmodSync(fakeShell, 0o755);
        const r = run(T.buildCommand("custom", "env", "true", { keepOpen: true }), { SHELL: fakeShell });
        assert.equal(r.status, 0, r.stderr);
        assert.equal(readFileSync(join(home, "shell.log"), "utf8"), "interactive\n");
    });
});

describe("buildBackground", () => {
    test("structure", () => {
        const c = T.buildBackground("make", { workdir: "~/src" });
        assert.equal(c, `cd "$HOME"/'src' 2>/dev/null || cd "$HOME" && out=$("\${SHELL:-/bin/sh}" -c 'make' 2>&1); rc=$?; `
            + 'printf "%s\\n" "$out" | tail -n 40; exit $rc');
        assert.ok(T.buildBackground("x", { sudo: true }).includes(`out=$(pkexec "\${SHELL:-/bin/sh}" -c 'x' 2>&1)`));
    });

    test("executes: exit code and the last 40 lines of merged output", () => {
        const r = run(T.buildBackground("seq 1 100; echo err >&2; exit 3", {}));
        assert.equal(r.status, 3);
        const lines = r.stdout.split("\n");
        assert.equal(lines.at(-1), "");
        assert.equal(lines.length - 1, 40);
        assert.equal(lines[0], "62");
        assert.equal(lines.at(-2), "err");
    });

    test("executes: success, quoting and workdir", () => {
        const r = run(T.buildBackground(`printf '%s' "$(pwd)"; printf ' %s' "it's" '$x'`, { workdir: "~/my dir" }));
        assert.equal(r.status, 0, r.stderr);
        assert.equal(r.stdout, join(home, "my dir") + " it's $x\n");
    });

    test("executes: no output gives a single empty line", () => {
        const r = run(T.buildBackground("true", {}));
        assert.equal(r.status, 0);
        assert.equal(r.stdout, "\n");
    });

    test("executes: sudo goes through pkexec", () => {
        const log = join(home, "privileged.log");
        const before = existsSync(log) ? readFileSync(log, "utf8") : "";
        const r = run(T.buildBackground("id -u >/dev/null; exit 0", { sudo: true }));
        assert.equal(r.status, 0, r.stderr);
        assert.equal(readFileSync(log, "utf8"), before + "pkexec\n");
    });
});
