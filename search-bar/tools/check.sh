#!/bin/sh
# Runs the project checks; works from any directory.
#
#   tools/check.sh            JS unit tests + qmllint
#   tools/check.sh --smoke    ... plus tools/smoke-test.sh (loads the widget headless)
#
# Steps:
#   1. node unit tests for package/contents/code/*.js (tests/js/*.test.mjs)
#   2. qmllint-qt6 over every .qml/.js file in package/contents. Only real errors
#      fail the check: syntax errors (qmllint id "syntax") and "critical" messages.
#      Everything else (unqualified access, missing KDE modules or properties that
#      qmllint cannot resolve without a running Plasma, ...) is only summarised.
#   3. with --smoke: tools/smoke-test.sh [SECONDS]
#
# Exit code: 0 when every step passed, 1 otherwise, 2 for usage errors.
set -u

root=$(cd "$(dirname "$0")/.." && pwd) || exit 2
smoke=0
smoke_secs=
verbose=0
for arg in "$@"; do
    case $arg in
        --smoke) smoke=1 ;;
        --smoke=*) smoke=1; smoke_secs=${arg#--smoke=} ;;
        -v|--verbose) verbose=1 ;;
        -h|--help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; echo "Options: --smoke[=SECONDS]  -v|--verbose (list every qmllint message)"; exit 0 ;;
        *) echo "unknown option: $arg (see --help)" >&2; exit 2 ;;
    esac
done

failed=0
fail() { failed=1; printf '%s\n' "FAIL: $*" >&2; }
section() { printf '\n== %s ==\n' "$*"; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/searchbar-check.XXXXXX") || exit 2
trap 'rm -rf "$tmp"' EXIT INT TERM

# ---- 1. JS unit tests --------------------------------------------------------
section "JS unit tests (node:test)"
if command -v node >/dev/null 2>&1; then
    if nice -n 10 node "$root/tests/js/run.mjs" >"$tmp/node.log" 2>&1; then
        grep -E '^ℹ (tests|pass|fail|todo|skipped)' "$tmp/node.log"
        # tests marked `todo` document known, reported issues; they do not fail the run
        sed -n 's/^ *✖ .* # \(.*\)$/  known issue (todo): \1/p' "$tmp/node.log" | sort -u
        echo "OK"
    else
        cat "$tmp/node.log"
        fail "JS unit tests"
    fi
else
    fail "node is not installed (sudo dnf install nodejs)"
fi

# ---- 2. qmllint ----------------------------------------------------------------
section "qmllint"
qmllint=
for c in qmllint-qt6 qmllint6 qmllint /usr/lib64/qt6/bin/qmllint /usr/lib/qt6/bin/qmllint; do
    if command -v "$c" >/dev/null 2>&1; then qmllint=$c; break; fi
done
if [ -z "$qmllint" ]; then
    fail "qmllint not found (sudo dnf install qt6-qtdeclarative-devel)"
elif ! command -v node >/dev/null 2>&1; then
    fail "node is needed to evaluate the qmllint report"
else
    find "$root/package/contents" -type f \( -name '*.qml' -o -name '*.js' \) | sort >"$tmp/files"
    # One file per line; split only on newlines so paths with spaces work.
    old_ifs=$IFS; IFS='
'
    set -f
    # shellcheck disable=SC2046
    set -- $(cat "$tmp/files")
    set +f; IFS=$old_ifs
    # Exit status of qmllint is not used: it is non-zero for mere import warnings too.
    nice -n 10 "$qmllint" --json "$tmp/qmllint.json" "$@" >"$tmp/qmllint.log" 2>&1
    if [ ! -s "$tmp/qmllint.json" ]; then
        cat "$tmp/qmllint.log"
        fail "qmllint produced no report"
    else
        QMLLINT_VERBOSE=$verbose node - "$tmp/qmllint.json" "$root/package/contents/" <<'EOF' || failed=1
const fs = require("fs");
const [report, base] = process.argv.slice(2);
const verbose = process.env.QMLLINT_VERBOSE === "1";
const data = JSON.parse(fs.readFileSync(report, "utf8"));
const isError = w => w.id === "syntax" || w.type === "critical";
const byKind = new Map();
const errors = [];
let files = 0;
for (const f of data.files || []) {
    files++;
    const name = String(f.filename).replace(base, "");
    for (const w of f.warnings || []) {
        const where = `${name}:${w.line ?? "?"}:${w.column ?? "?"}`;
        const line = `${where}: [${w.id || w.type}] ${w.message}`;
        if (isError(w)) {
            errors.push(line);
        } else {
            const key = w.id || w.type;
            byKind.set(key, (byKind.get(key) || 0) + 1);
            if (verbose) console.log("  " + line);
        }
    }
}
const summary = [...byKind].sort((a, b) => b[1] - a[1]).map(([k, n]) => `${n}× ${k}`).join(", ");
console.log(`${files} files linted; non-fatal warnings: ${summary || "none"}`);
if (errors.length) {
    for (const e of errors) console.log("  ERROR " + e);
    console.log(`FAIL: ${errors.length} syntax/critical error(s)`);
    process.exit(1);
}
console.log("OK (no syntax errors)" + (verbose || !summary ? "" : "  - use -v to list the warnings"));
EOF
    fi
fi

# ---- 3. smoke test -------------------------------------------------------------
if [ "$smoke" = 1 ]; then
    section "smoke test"
    # shellcheck disable=SC2086
    "$root/tools/smoke-test.sh" $smoke_secs
    case $? in
        0) ;;
        77) echo "smoke test skipped (Plasma tools missing)" ;;
        *) fail "smoke test" ;;
    esac
fi

echo
if [ "$failed" = 0 ]; then
    echo "All checks passed."
else
    echo "Some checks FAILED." >&2
fi
exit "$failed"
