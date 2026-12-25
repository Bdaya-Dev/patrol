// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import * as fs from "node:fs"
import * as os from "node:os"
import * as path from "node:path"
import { after, before, test } from "node:test"
import { fileURLToPath } from "node:url"
import { chromium, type LaunchOptions } from "playwright"
import { reachedFromFrame, startCrossSiteServer } from "./fixtures/storagePartitioning/crossSite.ts"
import { enableStoragePartitioning, partitionedLaunchOptions } from "./storagePartitioning.ts"

let server: Awaited<ReturnType<typeof startCrossSiteServer>>

before(async () => {
  server = await startCrossSiteServer()
})
after(() => server.close())

async function reached(launchOptions: LaunchOptions, topHost: string) {
  const browser = await chromium.launch(launchOptions)
  try {
    return await reachedFromFrame(browser, server.port, topHost)
  } finally {
    await browser.close()
  }
}

/** The launch options global setup leaves in its own process, which `setup.ts` launches with. */
async function partitioned(launchOptions: LaunchOptions): Promise<LaunchOptions> {
  const config = { projects: [{ use: { launchOptions } }] }
  const env = { ...process.env }
  process.env.PATROL_WEB_STORAGE_PARTITIONING = "true"
  try {
    await enableStoragePartitioning(config as never)
  } finally {
    process.env = env
  }
  return config.projects[0].use.launchOptions
}

test("by default Playwright lets a cross-site frame reach the first-party tab", async () => {
  assert.deepEqual(await reached({}, "127.0.0.1"), { broadcastChannel: true, localStorage: true })
})

test("with storage partitioning a cross-site frame reaches nothing", async () => {
  assert.deepEqual(await reached(await partitioned({}), "127.0.0.1"), {
    broadcastChannel: false,
    localStorage: false,
  })
})

test("with storage partitioning a same-site frame still reaches the tab", async () => {
  assert.deepEqual(await reached(await partitioned({}), "localhost"), {
    broadcastChannel: true,
    localStorage: true,
  })
})

// Each test worker loads the config again, so this is the only check that the
// option reaches the browser a test runs in.
test("a Playwright run with the runner's config partitions the test worker's browser", () => {
  const webRunner = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..")
  const out = fs.mkdtempSync(path.join(os.tmpdir(), "storage-partitioning-"))
  const cli = path.join(webRunner, "node_modules", "@playwright", "test", "cli.js")
  const spec = "tests/fixtures/storagePartitioning/crossSite.spec.ts"
  const run = spawnSync(process.execPath, [cli, "test", spec], {
    cwd: webRunner,
    env: {
      ...process.env,
      PATROL_WEB_STORAGE_PARTITIONING: "true",
      PATROL_WEB_SMOKE_MODE: "true",
      PATROL_WEB_HEADLESS: "true",
      PATROL_TEST_REPORT_DIR: path.join(out, "report"),
      PATROL_TEST_RESULTS_DIR: path.join(out, "results"),
    },
    encoding: "utf8",
  })
  assert.equal(run.status, 0, `playwright test failed:\n${run.stdout}\n${run.stderr}`)

  const results = path.join(out, "report", "patrol-internal-results.json")
  const { stats } = JSON.parse(fs.readFileSync(results, "utf8")) as { stats: { expected: number } }
  assert.equal(stats.expected, 1)
})

test("a caller's own --disable-features is kept, in the one switch Chromium reads last", () => {
  const result = partitionedLaunchOptions(["--disable-features=A,ThirdPartyStoragePartitioning,B"], {
    args: ["--disable-features=C", "--mute-audio"],
    ignoreDefaultArgs: ["--enable-automation"],
  })

  assert.deepEqual(result.args, ["--mute-audio", "--disable-features=A,B,C"])
  assert.deepEqual(result.ignoreDefaultArgs, ["--enable-automation"])
})

test("Playwright's features stay enabled for a caller who ignores its switch", () => {
  const playwright = "--disable-features=A,ThirdPartyStoragePartitioning"
  for (const ignoreDefaultArgs of [true, [playwright]]) {
    const result = partitionedLaunchOptions([playwright], {
      args: ["--disable-features=C,ThirdPartyStoragePartitioning"],
      ignoreDefaultArgs,
    })

    assert.deepEqual(result.args, ["--disable-features=C"])
    assert.deepEqual(result.ignoreDefaultArgs, ignoreDefaultArgs)
  }
})

test("a switch left with no features still overrides Playwright's", () => {
  const result = partitionedLaunchOptions(["--disable-features=ThirdPartyStoragePartitioning"], {})

  assert.deepEqual(result.args, ["--disable-features="])
})

test("with nothing to disable, the workers still get arguments they can parse", async () => {
  const { spawnargs } = await (async () => {
    const launched = await chromium.launchServer({ headless: true })
    try {
      return launched.process()
    } finally {
      await launched.close()
    }
  })()
  const config = {
    projects: [
      { use: { launchOptions: { ignoreDefaultArgs: spawnargs.filter(a => a.startsWith("--disable-features=")) } } },
    ],
  }
  const env = { ...process.env }
  process.env.PATROL_WEB_STORAGE_PARTITIONING = "true"
  try {
    await enableStoragePartitioning(config as never)
    assert.deepEqual(JSON.parse(process.env.PATROL_WEB_BROWSER_ARGS!), [])
  } finally {
    process.env = env
  }
})
