// Shared helpers for the JS unit tests.
//
// The files in package/contents/code/ are QML ".pragma library" scripts, not
// ES modules. They are loaded unmodified: the pragma line is blanked (so line
// numbers in stack traces stay correct) and the rest is evaluated in a fresh
// node:vm context, whose global object then exposes the declared functions.
import { readFileSync, mkdtempSync, rmSync, existsSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import vm from "node:vm";

export const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
export const CODE_DIR = join(ROOT, "package/contents/code");

export function loadQmlLibrary(name) {
    const file = join(CODE_DIR, name);
    const source = readFileSync(file, "utf8")
        .replace(/^[ \t]*\.pragma[ \t]+library[ \t]*$/m, "");
    // Only what the QML JS engine also offers; no require/process/etc.
    const context = vm.createContext({ console });
    vm.runInContext(source, context, { filename: file });
    return context;
}

// Objects created inside the vm context have a different Array/Object prototype,
// so deepStrictEqual against literals from this realm would fail; round-trip
// through JSON to compare plain data.
export function plain(value) {
    return JSON.parse(JSON.stringify(value));
}

// Creates a private temporary directory below $TMPDIR (removed by the returned cleanup).
export function makeTempDir(prefix = "searchbar-test-") {
    const dir = mkdtempSync(join(process.env.TMPDIR || tmpdir(), prefix));
    return { dir, cleanup: () => rmSync(dir, { recursive: true, force: true }) };
}

// Polls until `file` exists (or the timeout passes); detached commands finish
// asynchronously, after the launching shell has already returned.
export async function waitForFile(file, timeoutMs = 3000) {
    const end = Date.now() + timeoutMs;
    while (Date.now() < end) {
        if (existsSync(file)) {
            return true;
        }
        await new Promise(r => setTimeout(r, 25));
    }
    return existsSync(file);
}
