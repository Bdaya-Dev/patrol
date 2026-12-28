// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import assert from "node:assert/strict"
import { test } from "node:test"
import { chromium, type Page, type Route } from "playwright"
import type { InitialiseLog } from "./initialise.ts"

process.env.PATROL_WEB_INIT_TIMEOUT = "3000"
const { initialise, moduleLoadLimits, watchScripts } = await import("./initialise.ts")

const ORIGIN = "http://app.example.test"
const STALL = 1500
const LIMITS = { stallMs: STALL, totalMs: 20000 }
// A wait that lost its limit ends here, not at a default of the page.
const BOUNDED = { timeout: 30000 }

// Loads its scripts the way DDC does, and starts the app once all have run.
const DDC_PAGE = `<script>
  const load = src => new Promise(done => {
    const script = document.createElement("script")
    script.src = src
    script.async = false
    script.onload = done
    document.head.appendChild(script)
  })
  const libraries = window.libraries ?? ["/app.dart.lib.js?token=secret"]
  Promise.all(["/dart_sdk.js", ...libraries].map(load)).then(() => {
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
  // A wait that lost its limit fails here instead of keeping the run open.
  const guard = setTimeout(() => void browser.close(), 25000)
  try {
    const page = await browser.newPage()
    page.setDefaultTimeout(0) // as on a test page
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
    clearTimeout(guard)
    await browser.close()
  }
}

async function start(page: Page, options: Parameters<typeof initialise>[2] = {}) {
  const scripts = watchScripts(page)
  await page.goto(ORIGIN, { waitUntil: "domcontentloaded" })
  const reloads: string[] = []
  const { log, entries } = recorder()
  const done = initialise(page, scripts, {
    limits: LIMITS,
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

test("a page whose scripts all load starts without a reload", BOUNDED, async () => {
  await withPage(DDC_PAGE, [ok], async (page, loads) => {
    const { done, reloads, entries } = await start(page)
    await done
    assert.equal(await appStarted(page), true)
    assert.equal(loads(), 1)
    assert.deepEqual(reloads, [])
    assert.deepEqual(failures(entries), [])
  })
})

test("a script that never answers is logged, reloaded once, then fails the start", BOUNDED, async () => {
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
      assert.ok(failure.scripts[0].ms >= STALL - 200)
    }
    assert.ok(!JSON.stringify(entries).includes("secret"), "the query must not be logged")
    assert.ok(!entries.some(entry => entry.message.includes("non-DDC")))
  })
})

for (const [title, answer, status] of [
  ["is refused", refused, "net::ERR_CONNECTION_REFUSED"],
  ["answers 500", serverError, 500],
] as const) {
  test(`a script that ${title} is logged with that status`, BOUNDED, async () => {
    await withPage(DDC_PAGE, [answer], async page => {
      const { done, entries } = await start(page)
      await assert.rejects(done, /did not load/)
      assert.equal(failures(entries)[0].scripts[0].status, status)
    })
  })
}

test("a page that loads on the second try starts, and reports the reload", BOUNDED, async () => {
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

test("a page that may not be reloaded fails at the first limit", BOUNDED, async () => {
  await withPage(DDC_PAGE, [never], async (page, loads) => {
    const { done, reloads } = await start(page, { reload: false })
    await assert.rejects(done, /did not load/)
    assert.equal(loads(), 1)
    assert.deepEqual(reloads, [])
  })
})

test("a build without DDC modules starts without a module wait", BOUNDED, async () => {
  const html = `<script>window.__patrol__onInitialised = () => { window.started = true }</script>`
  await withPage(html, [ok], async page => {
    const { done, reloads } = await start(page, { limits: { stallMs: 5000, totalMs: 600000 } })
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

/** A DDC page with [count] libraries, the n-th answered after n times [gap] ms. */
async function withSlowPage(count: number, gap: number, body: (page: Page, loads: () => number) => Promise<void>) {
  const libraries = Array.from({ length: count }, (_, i) => `/slow/${i + 1}.dart.lib.js`)
  const html = `<script>window.libraries = ${JSON.stringify(libraries)}</script>${DDC_PAGE}`
  await withPage(html, [ok], async (page, loads) => {
    await page.route("**/slow/*", async route => {
      const n = parseInt(new URL(route.request().url()).pathname.split("/")[2])
      await new Promise(resolve => setTimeout(resolve, n * gap))
      await ok(route)
    })
    await body(page, loads)
  })
}

test("scripts that keep arriving for longer than the stall limit are waited for", BOUNDED, async () => {
  await withSlowPage(8, 500, async (page, loads) => {
    const { done, entries } = await start(page)
    await done
    assert.equal(await appStarted(page), true)
    assert.equal(loads(), 1)
    assert.deepEqual(failures(entries), [])
  })
})

test("scripts still arriving at the overall limit fail the start without a reload", BOUNDED, async () => {
  await withSlowPage(12, 500, async (page, loads) => {
    const { done } = await start(page, { limits: { stallMs: STALL, totalMs: 2500 } })
    await assert.rejects(done, /still loading after 2500 ms/)
    assert.equal(loads(), 1)
  })
})

test("the loader's global marks a DDC page whose loader was not seen", BOUNDED, async () => {
  await withPage("<script>window.$dartLoader = {}</script>", [ok], async page => {
    const { done, entries } = await start(page, { reload: false })
    await assert.rejects(done, /DDC modules did not load/)
    assert.ok(!entries.some(entry => entry.message.includes("non-DDC")))
  })
})

test("the module limits leave room for a second load and the test", () => {
  assert.deepEqual(moduleLoadLimits(), { stallMs: 60000, totalMs: Infinity })
  assert.deepEqual(moduleLoadLimits(600000), { stallMs: 60000, totalMs: 480000 })
  assert.deepEqual(moduleLoadLimits(120000), { stallMs: 30000, totalMs: 96000 })
})
