// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import assert from "node:assert/strict"
import { test } from "node:test"
import { chromium, type Page, type Route } from "playwright"
import type { InitialiseLog } from "./initialise.ts"

process.env.PATROL_WEB_INIT_TIMEOUT = "3000"
const { initialise, moduleLoadLimit, watchScripts } = await import("./initialise.ts")

const ORIGIN = "http://app.example.test"
const LIMIT = 1500

// Loads its scripts the way DDC does, and starts the app once all have run.
const DDC_PAGE = `<script>
  const load = src => new Promise(done => {
    const script = document.createElement("script")
    script.src = src
    script.async = false
    script.onload = done
    document.head.appendChild(script)
  })
  Promise.all([load("/dart_sdk.js"), load("/app.dart.lib.js?token=secret")]).then(() => {
    window.$dartRunMain = () => {
      window.$dartMainExecuted = true
      window.__patrol__onInitialised = () => { window.started = true }
    }
  })
</script>`

/** How the app's library script is answered on each load of the page; the last entry repeats. */
type Answer = (route: Route) => Promise<void> | void
const ok: Answer = route => route.fulfill({ contentType: "text/javascript", body: "" })
const never: Answer = () => {}
const refused: Answer = route => route.abort("connectionrefused")
const serverError: Answer = route => route.fulfill({ status: 500, body: "" })

type Entry = { level: string; fields: Record<string, unknown> | null; message: string }

function recorder(): { log: InitialiseLog; entries: Entry[] } {
  const entries: Entry[] = []
  const at = (level: string) => (first: unknown, second?: unknown) => {
    entries.push(
      typeof first === "string"
        ? { level, fields: null, message: first }
        : { level, fields: first as Record<string, unknown>, message: String(second) },
    )
  }
  return { log: { info: at("info"), error: at("error") }, entries }
}

async function withPage(html: string, answers: Answer[], body: (page: Page, loads: () => number) => Promise<void>) {
  const browser = await chromium.launch()
  try {
    const page = await browser.newPage()
    let loads = 0
    await page.route("**/*", route => {
      const { pathname } = new URL(route.request().url())
      if (route.request().resourceType() === "document") {
        loads++
        return route.fulfill({ contentType: "text/html", body: html })
      }
      if (pathname === "/app.dart.lib.js") return (answers[loads - 1] ?? answers[answers.length - 1])(route)
      return ok(route)
    })
    await body(page, () => loads)
  } finally {
    await browser.close()
  }
}

async function start(page: Page, options: Parameters<typeof initialise>[2] = {}) {
  const scripts = watchScripts(page)
  await page.goto(ORIGIN, { waitUntil: "domcontentloaded" })
  const reloads: string[] = []
  const { log, entries } = recorder()
  const done = initialise(page, scripts, {
    moduleLoadTimeout: LIMIT,
    onReload: description => reloads.push(description),
    log,
    ...options,
  })
  return { done, reloads, entries }
}

const failures = (entries: Entry[]) =>
  entries
    .filter(entry => entry.level === "error")
    .map(entry => entry.fields as { attempt: number; scripts: { url: string; status: unknown; ms: number }[] })

const appStarted = (page: Page) => page.evaluate(() => (window as { started?: boolean }).started === true)

test("a page whose scripts all load starts without a reload", async () => {
  await withPage(DDC_PAGE, [ok], async (page, loads) => {
    const { done, reloads, entries } = await start(page)
    await done
    assert.equal(await appStarted(page), true)
    assert.equal(loads(), 1)
    assert.deepEqual(reloads, [])
    assert.deepEqual(failures(entries), [])
  })
})

test("a script that never answers is logged, reloaded once, then fails the start", async () => {
  await withPage(DDC_PAGE, [never], async (page, loads) => {
    const { done, reloads, entries } = await start(page)
    await assert.rejects(done, /did not load.*app\.dart\.lib\.js/s)
    assert.equal(loads(), 2)
    assert.equal(reloads.length, 1)
    const logged = failures(entries)
    assert.deepEqual(
      logged.map(f => f.attempt),
      [1, 2],
    )
    for (const failure of logged) {
      assert.equal(failure.scripts.length, 1)
      assert.equal(failure.scripts[0].url, `${ORIGIN}/app.dart.lib.js`)
      assert.equal(failure.scripts[0].status, "no answer")
      assert.ok(failure.scripts[0].ms >= LIMIT - 200)
    }
    assert.ok(!JSON.stringify(entries).includes("secret"), "the query must not be logged")
    assert.ok(!entries.some(entry => entry.message.includes("non-DDC")))
  })
})

for (const [title, answer, status] of [
  ["is refused", refused, "net::ERR_CONNECTION_REFUSED"],
  ["answers 500", serverError, 500],
] as const) {
  test(`a script that ${title} is logged with that status`, async () => {
    await withPage(DDC_PAGE, [answer], async page => {
      const { done, entries } = await start(page)
      await assert.rejects(done, /did not load/)
      assert.equal(failures(entries)[0].scripts[0].status, status)
    })
  })
}

test("a page that loads on the second try starts, and reports the reload", async () => {
  await withPage(DDC_PAGE, [never, ok], async (page, loads) => {
    const { done, reloads, entries } = await start(page)
    await done
    assert.equal(await appStarted(page), true)
    assert.equal(loads(), 2)
    assert.equal(reloads.length, 1)
    assert.match(reloads[0], /app\.dart\.lib\.js/)
    assert.equal(failures(entries).length, 1)
  })
})

test("a page that may not be reloaded fails at the first limit", async () => {
  await withPage(DDC_PAGE, [never], async (page, loads) => {
    const { done, reloads } = await start(page, { reload: false })
    await assert.rejects(done, /did not load/)
    assert.equal(loads(), 1)
    assert.deepEqual(reloads, [])
  })
})

test("a build without DDC modules starts without a module wait", async () => {
  const html = `<script>window.__patrol__onInitialised = () => { window.started = true }</script>`
  await withPage(html, [ok], async page => {
    const { done, reloads } = await start(page, { moduleLoadTimeout: 600000 })
    await done
    assert.equal(await appStarted(page), true)
    assert.deepEqual(reloads, [])
  })
})

test("the wait for the app to initialise ends at its own limit", { timeout: 20000 }, async () => {
  await withPage("<p>never starts</p>", [ok], async page => {
    const { done } = await start(page)
    await assert.rejects(done, /Timeout 3000ms exceeded/)
  })
})

test("the module limit leaves most of the test's time", () => {
  assert.equal(moduleLoadLimit(), 180000)
  assert.equal(moduleLoadLimit(0), 180000)
  assert.equal(moduleLoadLimit(900000), 180000)
  assert.equal(moduleLoadLimit(120000), 40000)
})
