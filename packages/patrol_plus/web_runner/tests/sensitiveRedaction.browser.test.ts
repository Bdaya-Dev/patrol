import assert from "node:assert/strict"
import * as path from "node:path"
import { test } from "node:test"
import { fileURLToPath, pathToFileURL } from "node:url"
import { chromium, type Page } from "playwright"
import { installSensitiveRedaction, validateSelectorsOrThrow } from "./sensitiveRedaction.ts"

/**
 * Drives a REAL Chromium page (same `playwright` dependency `tests/setup.ts`
 * launches for the full harness — nothing new added) against the minimal
 * static fixture at `../fixtures/sensitiveRedactionFixture.html`.
 *
 * Loaded via `page.goto(file://...)`, NOT `page.setContent(...)` like
 * `inFlowSafety.browser.test.ts` uses for its own fixture — confirmed live,
 * 2026-10-27: `page.addInitScript` (what `installSensitiveRedaction` and the
 * real `tests/setup.ts`/`tests/test.spec.ts` both rely on for
 * `window.__patrol__isInitialised`) never fires for `setContent`-loaded
 * content at all, only for a real navigation. The real web_runner always
 * reaches the app via `page.goto(baseURL)`, so `goto` is also the only
 * faithful way to exercise this code path in a test.
 *
 * Proves "an obscured field never appears unmasked in a captured artifact"
 * the only way that claim can actually be checked: by reading the PIXELS a
 * real screenshot produced (the same pixels a video frame would show — both
 * render the same composited page; a `--web-trace`'s action-argument/DOM-
 * snapshot recording is a SEPARATE, unrelated capture this feature does
 * NOT reach — see sensitiveRedaction.ts's own doc comment), not by
 * inspecting DOM text or trusting that a CSS rule was applied. Every region
 * is checked BOTH with redaction off (the
 * control — proves the fixture's secret is genuinely visible/non-uniform
 * absent this feature, so a passing "is masked" assertion isn't vacuous)
 * and on (the fix).
 */

const fixtureUrl = pathToFileURL(
  path.join(path.dirname(fileURLToPath(import.meta.url)), "fixtures", "sensitiveRedactionFixture.html"),
).href

const MASK_COLOR = "#FF00FF"
const MASK_RGB: [number, number, number] = [0xff, 0x00, 0xff]

/**
 * Screenshots the element at [selector], decodes the PNG using the
 * BROWSER's own (real, not reimplemented) PNG decoder via `<img>`/canvas —
 * no Node-side image-parsing dependency needed — and returns every pixel as
 * `[r, g, b, a]`.
 */
async function pixelsOf(page: Page, selector: string): Promise<Array<[number, number, number, number]>> {
  const box = await page.locator(selector).boundingBox()
  if (!box) {
    throw new Error(`${selector}: no bounding box (not visible?)`)
  }
  const buffer = await page.screenshot({ clip: box })
  const base64 = buffer.toString("base64")

  const flat = await page.evaluate(async b64 => {
    const img = new Image()
    img.src = `data:image/png;base64,${b64}`
    await img.decode()
    const canvas = document.createElement("canvas")
    canvas.width = img.naturalWidth
    canvas.height = img.naturalHeight
    const ctx = canvas.getContext("2d")!
    ctx.drawImage(img, 0, 0)
    return Array.from(ctx.getImageData(0, 0, canvas.width, canvas.height).data)
  }, base64)

  const pixels: Array<[number, number, number, number]> = []
  for (let i = 0; i < flat.length; i += 4) {
    pixels.push([flat[i]!, flat[i + 1]!, flat[i + 2]!, flat[i + 3]!])
  }
  return pixels
}

function isUniformMaskColor(pixels: Array<[number, number, number, number]>): boolean {
  return pixels.every(([r, g, b, a]) => r === MASK_RGB[0] && g === MASK_RGB[1] && b === MASK_RGB[2] && a === 255)
}

test(
  "installSensitiveRedaction: a password input, a displayed-text secret, and a " +
    "CANVAS-PAINTED secret (standing in for Flutter CanvasKit, which paints real " +
    "pixels onto a <canvas> with no visually-styleable DOM node at that position) " +
    "are all fully covered by a solid mask colour in a real screenshot",
  async t => {
    const browser = await chromium.launch()
    t.after(() => browser.close())

    // ---- control: redaction OFF — the fixture's secrets are genuinely
    // visible (not already uniform for some unrelated reason), so a later
    // "is masked" pass isn't trivially true. -------------------------------
    const controlPage = await browser.newPage({ viewport: { width: 400, height: 300 } })
    t.after(() => controlPage.close())
    await controlPage.goto(fixtureUrl, { waitUntil: "load" })

    for (const selector of ["#pw-echo", "#displayed-secret", "#canvas-secret"]) {
      const pixels = await pixelsOf(controlPage, selector)
      assert.ok(!isUniformMaskColor(pixels), `${selector}: control run should NOT already be a uniform mask colour`)
    }

    // ---- fix: redaction ON — every region is now a solid, fully opaque
    // mask-colour box, pixel for pixel. ------------------------------------
    const page = await browser.newPage({ viewport: { width: 400, height: 300 } })
    t.after(() => page.close())
    await installSensitiveRedaction(page, {
      selectors: ['input[type="password"]', "[data-patrol-sensitive]"],
      maskColor: MASK_COLOR,
    })
    await page.goto(fixtureUrl, { waitUntil: "load" })
    // The overlay is driven by requestAnimationFrame; give it a couple of
    // frames to run before the first screenshot.
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))

    // The password INPUT itself: default selector, matched directly.
    assert.ok(isUniformMaskColor(await pixelsOf(page, "#pw")), "#pw should be fully masked")

    // The plain displayed-secret div: matched via the custom
    // [data-patrol-sensitive] selector, not the default list.
    assert.ok(isUniformMaskColor(await pixelsOf(page, "#displayed-secret")), "#displayed-secret should be fully masked")

    // The canvas-painted secret: masked via #canvas-proxy, a separate,
    // normally-invisible element positioned exactly over the canvas'
    // painted region — proving the overlay technique works even when the
    // real pixels come from a canvas the matched element has no visual
    // connection to (the CanvasKit case).
    assert.ok(
      isUniformMaskColor(await pixelsOf(page, "#canvas-secret")),
      "#canvas-secret (painted on a <canvas>, masked via the #canvas-proxy sibling) should be fully masked",
    )
  },
)

test("installSensitiveRedaction: selectors=[] is a true no-op (no overlay host is ever created)", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage()
  t.after(() => page.close())

  await installSensitiveRedaction(page, { selectors: [], maskColor: MASK_COLOR })
  await page.goto(fixtureUrl, { waitUntil: "load" })
  await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))

  const hostExists = await page.evaluate(() => document.getElementById("__patrol_redaction_host__") !== null)
  assert.equal(hostExists, false)
})

test("validateSelectorsOrThrow: rejects a malformed selector before the run, naming it in the error", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage()
  t.after(() => page.close())

  // Playwright's own `text=...` selector syntax is exactly what a caller is
  // likely to pass, and is NOT valid native CSS -- this is the reviewer's
  // own PROBE1b case on PR #66 (NEEDS-CHANGES at c56de2f).
  await assert.rejects(
    () => validateSelectorsOrThrow(page, ['input[type="password"]', "[data-patrol-sensitive]", "text=Account number"]),
    (err: Error) => {
      assert.match(err.message, /invalid CSS selector/)
      assert.match(err.message, /text=Account number/)
      return true
    },
  )
})

test("validateSelectorsOrThrow: resolves cleanly when every selector is valid CSS", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage()
  t.after(() => page.close())

  await assert.doesNotReject(() =>
    validateSelectorsOrThrow(page, ['input[type="password"]', "[data-patrol-sensitive]"]),
  )
})

test(
  "installSensitiveRedaction: rejects the exact selector set from the reviewer's PROBE1b " +
    "on PR #66 (NEEDS-CHANGES at c56de2f) -- before this fix, that set reached the page and " +
    "silently disabled masking for #pw and #displayed-secret too (boxes:0 pwMasked:false)",
  async t => {
    const browser = await chromium.launch()
    t.after(() => browser.close())
    const page = await browser.newPage({ viewport: { width: 400, height: 300 } })
    t.after(() => page.close())

    // PROBE1a baseline (still works): no malformed selector -- both #pw and
    // #displayed-secret are masked.
    await installSensitiveRedaction(page, {
      selectors: ['input[type="password"]', "[data-patrol-sensitive]"],
      maskColor: MASK_COLOR,
    })
    await page.goto(fixtureUrl, { waitUntil: "load" })
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))))
    assert.ok(isUniformMaskColor(await pixelsOf(page, "#pw")), "PROBE1a: #pw should be masked")
    assert.ok(
      isUniformMaskColor(await pixelsOf(page, "#displayed-secret")),
      "PROBE1a: #displayed-secret should be masked",
    )

    // PROBE1b: adding the malformed "text=Account number" selector must now
    // reject loudly (validateSelectorsOrThrow runs before anything is
    // installed), not silently disable masking for the other two.
    const page2 = await browser.newPage({ viewport: { width: 400, height: 300 } })
    t.after(() => page2.close())
    await assert.rejects(() =>
      installSensitiveRedaction(page2, {
        selectors: ['input[type="password"]', "[data-patrol-sensitive]", "text=Account number"],
        maskColor: MASK_COLOR,
      }),
    )
  },
)

const twoFrames = () => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))

// openNewPage and window.open popups get pages of their own. The overlay is
// installed on the browser context, so those pages are masked too.
test("installSensitiveRedaction: masks pages the test opens later, and popups", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const context = await browser.newContext({ viewport: { width: 400, height: 300 } })
  t.after(() => context.close())
  const page = await context.newPage()

  await installSensitiveRedaction(page, { selectors: ['input[type="password"]'], maskColor: MASK_COLOR })
  await page.goto(fixtureUrl, { waitUntil: "load" })

  const second = await context.newPage()
  await second.goto(fixtureUrl, { waitUntil: "load" })
  await second.evaluate(twoFrames)
  assert.ok(isUniformMaskColor(await pixelsOf(second, "#pw")), "#pw on a second page should be masked")

  const [popup] = await Promise.all([
    context.waitForEvent("page"),
    page.evaluate(url => void window.open(url, "_blank", "width=400,height=300"), fixtureUrl),
  ])
  await popup.waitForLoadState("load")
  await popup.evaluate(twoFrames)
  assert.ok(isUniformMaskColor(await pixelsOf(popup, "#pw")), "#pw in a popup should be masked")
})

// The attached Chrome of `patrol develop` already shows the app when the
// overlay is installed, so no init script runs until the next navigation.
test("installSensitiveRedaction: masks a page that is already loaded", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 400, height: 300 } })
  t.after(() => page.close())

  await page.goto(fixtureUrl, { waitUntil: "load" })
  await installSensitiveRedaction(page, { selectors: ['input[type="password"]'], maskColor: MASK_COLOR })
  await page.evaluate(twoFrames)
  assert.ok(isUniformMaskColor(await pixelsOf(page, "#pw")), "#pw should be masked without a navigation")

  // Installing again, or navigating, must not start a second overlay loop.
  await installSensitiveRedaction(page, { selectors: ['input[type="password"]'], maskColor: MASK_COLOR })
  await page.reload({ waitUntil: "load" })
  await page.evaluate(twoFrames)
  assert.equal(await page.evaluate(() => document.querySelectorAll("#__patrol_redaction_host__").length), 1)
})

// A broad selector such as `div` also matches the overlay's own boxes. They
// must not count, or a new box is added for each box every frame.
test("installSensitiveRedaction: the overlay never masks its own boxes", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 400, height: 300 } })
  t.after(() => page.close())

  await installSensitiveRedaction(page, { selectors: ["div"], maskColor: MASK_COLOR })
  await page.goto(fixtureUrl, { waitUntil: "load" })
  for (let i = 0; i < 5; i++) {
    await page.evaluate(twoFrames)
  }

  const counts = await page.evaluate(() => {
    const host = document.getElementById("__patrol_redaction_host__")!
    const appDivs = Array.from(document.querySelectorAll("div")).filter(el => !host.contains(el))
    return { boxes: host.children.length, appDivs: appDivs.length }
  })
  assert.equal(counts.boxes, counts.appDivs)
})

test("installSensitiveRedaction: rejects a mask colour that is not fully opaque", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage()
  t.after(() => page.close())

  for (const maskColor of ["rgba(255, 0, 255, 0.5)", "#FF00FF80", "transparent", "not-a-colour"]) {
    await assert.rejects(
      () => installSensitiveRedaction(page, { selectors: ['input[type="password"]'], maskColor }),
      /fully opaque/,
      maskColor,
    )
  }
  await assert.doesNotReject(() =>
    installSensitiveRedaction(page, { selectors: ['input[type="password"]'], maskColor: "black" }),
  )
})

const frameFixtureUrl = pathToFileURL(
  path.join(path.dirname(fileURLToPath(import.meta.url)), "fixtures", "sensitiveRedactionFrameFixture.html"),
).href

/** Like pixelsOf, for an element inside the iframe `#frame`. */
async function pixelsInFrame(page: Page, selector: string): Promise<Array<[number, number, number, number]>> {
  const box = await page.frameLocator("#frame").locator(selector).boundingBox()
  if (!box) {
    throw new Error(`#frame ${selector}: no bounding box (not visible?)`)
  }
  const buffer = await page.screenshot({ clip: box })
  const flat = await page.evaluate(async b64 => {
    const img = new Image()
    img.src = `data:image/png;base64,${b64}`
    await img.decode()
    const canvas = document.createElement("canvas")
    canvas.width = img.naturalWidth
    canvas.height = img.naturalHeight
    const ctx = canvas.getContext("2d")!
    ctx.drawImage(img, 0, 0)
    return Array.from(ctx.getImageData(0, 0, canvas.width, canvas.height).data)
  }, buffer.toString("base64"))
  const pixels: Array<[number, number, number, number]> = []
  for (let i = 0; i < flat.length; i += 4) {
    pixels.push([flat[i]!, flat[i + 1]!, flat[i + 2]!, flat[i + 3]!])
  }
  return pixels
}

// In "page" isolation mode the tests share one context. If registering the
// init script fails once, the next test must try again, not run unmasked.
test("installSensitiveRedaction: a failed registration is retried by the next install", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const context = await browser.newContext({ viewport: { width: 400, height: 300 } })
  t.after(() => context.close())

  const addInitScript = context.addInitScript.bind(context)
  let calls = 0
  context.addInitScript = (async (...args: Parameters<typeof addInitScript>) => {
    calls++
    if (calls === 1) {
      throw new Error("addInitScript failed")
    }
    return addInitScript(...args)
  }) as typeof context.addInitScript

  const first = await context.newPage()
  await assert.rejects(
    () => installSensitiveRedaction(first, { selectors: ['input[type="password"]'], maskColor: MASK_COLOR }),
    /addInitScript failed/,
  )

  const second = await context.newPage()
  await installSensitiveRedaction(second, { selectors: ['input[type="password"]'], maskColor: MASK_COLOR })
  await second.goto(fixtureUrl, { waitUntil: "load" })
  await second.evaluate(twoFrames)
  assert.equal(calls, 2)
  assert.ok(isUniformMaskColor(await pixelsOf(second, "#pw")), "#pw should be masked after the retry")
})

// Init scripts only run on the next navigation, so a frame that is already
// loaded needs the overlay put in directly, like the main frame.
test("installSensitiveRedaction: masks an iframe that is already loaded", async t => {
  const browser = await chromium.launch()
  t.after(() => browser.close())
  const page = await browser.newPage({ viewport: { width: 400, height: 300 } })
  t.after(() => page.close())

  await page.goto(frameFixtureUrl, { waitUntil: "load" })
  assert.ok(!isUniformMaskColor(await pixelsInFrame(page, "#pw")), "control: the field is visible before install")

  await installSensitiveRedaction(page, { selectors: ['input[type="password"]'], maskColor: MASK_COLOR })
  await page.evaluate(twoFrames)
  await page
    .frameLocator("#frame")
    .locator("#pw")
    .evaluate(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))))
  assert.ok(isUniformMaskColor(await pixelsInFrame(page, "#pw")), "#pw inside the iframe should be masked")
})
