import assert from "node:assert/strict"
import { test } from "node:test"
import { chromium } from "playwright"
import { enableCanvasKitSemantics } from "./canvasKitSemantics.ts"

/**
 * Real-Chromium checks for the semantics step, with small pages that stand in
 * for the Flutter web engine's behaviour (the engine itself needs a built app,
 * which this suite does not have). The engine's relevant behaviour, from
 * flutter_web_sdk/lib/_engine/engine/semantics: it adds
 * `<flt-semantics-placeholder>`, enables semantics on a click on it OR when the
 * framework sends the first semantics update, and in both cases removes the
 * placeholder and starts creating `<flt-semantics>` nodes under
 * `<flt-semantics-host>`.
 */

const SEMANTICS_ON = `<flt-semantics-host><flt-semantics role="button"></flt-semantics></flt-semantics-host>`

async function settlesWithin<T>(ms: number, promise: Promise<T>): Promise<T | "timed-out"> {
  let timer: NodeJS.Timeout | undefined
  const watchdog = new Promise<"timed-out">(resolve => {
    timer = setTimeout(() => resolve("timed-out"), ms)
  })
  try {
    return await Promise.race([promise, watchdog])
  } finally {
    clearTimeout(timer)
  }
}

test("premise: Playwright's dispatchEvent on a vanished element waits for it unless given a timeout", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.setContent(`<flt-semantics-placeholder></flt-semantics-placeholder>`)
  const placeholder = page.locator("flt-semantics-placeholder")
  await placeholder.waitFor({ state: "attached", timeout: 2000 })
  await page.evaluate(() => document.querySelector("flt-semantics-placeholder")?.remove())

  const unbounded = await settlesWithin(
    1500,
    placeholder.dispatchEvent("click").catch(() => "rejected"),
  )
  assert.equal(unbounded, "timed-out", "without a timeout the call does not settle")

  const bounded = await settlesWithin(
    5000,
    placeholder.dispatchEvent("click", undefined, { timeout: 300 }).then(
      () => "resolved",
      () => "rejected",
    ),
  )
  assert.equal(bounded, "rejected", "with a timeout the call rejects")
})

test("a click on the placeholder turns semantics on, as in the engine: returns true", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.setContent(`<flt-semantics-placeholder></flt-semantics-placeholder><script>
    const placeholder = document.querySelector("flt-semantics-placeholder")
    placeholder.addEventListener("click", () => {
      placeholder.remove()
      document.body.insertAdjacentHTML("beforeend", ${JSON.stringify(SEMANTICS_ON)})
    })
  </script>`)

  assert.equal(await settlesWithin(10_000, enableCanvasKitSemantics(page, 3000)), true)
  assert.equal(await page.locator("flt-semantics-host flt-semantics").count(), 1)
})

test("semantics turn on by themselves and the placeholder goes: returns true, whichever side of the click it lands", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())

  // Spread the removal over the window in which the runner looks for the
  // placeholder and clicks it; before the fix, some of these never returned.
  for (const delayMs of [0, 5, 15, 30, 60, 120]) {
    const page = await browser.newPage()
    await page.setContent(`<flt-semantics-placeholder></flt-semantics-placeholder><script>
      setTimeout(() => {
        document.querySelector("flt-semantics-placeholder")?.remove()
        document.body.insertAdjacentHTML("beforeend", ${JSON.stringify(SEMANTICS_ON)})
      }, ${delayMs})
    </script>`)
    const result = await settlesWithin(10_000, enableCanvasKitSemantics(page, 2000))
    assert.equal(result, true, `placeholder removed after ${delayMs} ms`)
    await page.close()
  }
})

test("an empty semantics host does not count as semantics on: the placeholder is still clicked", async t => {
  // The engine creates <flt-semantics-host> for every view whether or not
  // semantics are on; only <flt-semantics> nodes inside it mean they are. A
  // check that looked at the host alone would skip the click on every page.
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.setContent(`<flt-semantics-host></flt-semantics-host><flt-semantics-placeholder></flt-semantics-placeholder><script>
    window.__placeholderClicked = false
    const placeholder = document.querySelector("flt-semantics-placeholder")
    placeholder.addEventListener("click", () => {
      window.__placeholderClicked = true
      placeholder.remove()
      document.querySelector("flt-semantics-host").insertAdjacentHTML("beforeend", "<flt-semantics></flt-semantics>")
    })
  </script>`)

  assert.equal(await settlesWithin(10_000, enableCanvasKitSemantics(page, 3000)), true)
  assert.equal(
    await page.evaluate(() => (window as unknown as { __placeholderClicked: boolean }).__placeholderClicked),
    true,
    "the placeholder must be clicked when the host is present but empty",
  )
})

test("semantics already on and no placeholder: returns true at once instead of waiting out the timeout", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.setContent(SEMANTICS_ON)

  const started = Date.now()
  assert.equal(await settlesWithin(10_000, enableCanvasKitSemantics(page, 15_000)), true)
  assert.ok(Date.now() - started < 3000)
})

test("no placeholder and no semantics (HTML renderer): returns false after the timeout", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage()
  await page.setContent(`<div>plain page</div>`)

  assert.equal(await settlesWithin(10_000, enableCanvasKitSemantics(page, 300)), false)
})
