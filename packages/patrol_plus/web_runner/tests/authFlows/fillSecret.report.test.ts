// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import * as fs from "node:fs"
import * as os from "node:os"
import * as path from "node:path"
import { test } from "node:test"
import { fileURLToPath } from "node:url"

const here = path.dirname(fileURLToPath(import.meta.url))
const webRunner = path.resolve(here, "..", "..")
const config = path.join(here, "fixtures", "fillSecretReport", "playwright.config.ts")

// Runs a real Playwright test that fills a password with fillSecret and
// checks every step title the reporters receive (the html report shows the
// same titles). A plain fill() of a second field is the control: its value
// must show up, or the check would prove nothing.
test("fillSecret keeps the value out of every Playwright step title", () => {
  const out = path.join(fs.mkdtempSync(path.join(os.tmpdir(), "fillsecret-report-")), "titles.json")
  // Runs Playwright's CLI through node itself, with no shell, so a path with
  // spaces stays one argument.
  const cli = path.join(webRunner, "node_modules", "@playwright", "test", "cli.js")
  const run = spawnSync(process.execPath, [cli, "test", "-c", config], {
    cwd: webRunner,
    env: { ...process.env, STEP_TITLES_FILE: out },
    encoding: "utf8",
  })
  assert.equal(run.status, 0, `playwright test failed:\n${run.stdout}\n${run.stderr}`)

  const { titles, failures } = JSON.parse(fs.readFileSync(out, "utf8")) as { titles: string[]; failures: string[] }
  assert.deepEqual(failures, [])
  assert.ok(
    titles.some(title => title.includes("PLAINFILL-VALUE-9c1d")),
    `control: plain fill() value missing from step titles: ${JSON.stringify(titles)}`,
  )
  const leaked = titles.filter(title => title.includes("FILLSECRET-VALUE-7f3a"))
  assert.deepEqual(leaked, [])
})
