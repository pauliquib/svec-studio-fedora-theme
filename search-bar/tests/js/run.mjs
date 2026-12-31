#!/usr/bin/env node
// Runs every tests/js/*.test.mjs with the built-in node:test runner.
// Works from any working directory:  node tests/js/run.mjs
import { run } from "node:test";
import { spec } from "node:test/reporters";
import { readdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const files = readdirSync(here).filter(f => f.endsWith(".test.mjs")).sort().map(f => join(here, f));

let failed = false;
const stream = run({ files, concurrency: 1 });
stream.on("test:fail", event => {
    // `todo` tests (documented known issues) are reported but do not fail the run
    if (!event.todo) failed = true;
});
stream.compose(spec).pipe(process.stdout);
stream.on("end", () => { process.exitCode = failed ? 1 : 0; });
