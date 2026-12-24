// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import assert from "node:assert/strict"
import { after, afterEach, before, beforeEach, test } from "node:test"
import { chromium, type Browser, type Page } from "playwright"
import { fillSecret } from "./fillSecret.ts"

let browser: Browser
let page: Page

before(async () => {
  browser = await chromium.launch()
})

beforeEach(async () => {
  page = await browser.newPage()
})

afterEach(async () => {
  await page.close()
})

after(async () => {
  await browser.close()
})

type Recorded = { events: string[]; trackerWrites: string[] }

test("fillSecret sets the value and fires bubbling input and change events", async () => {
  await page.setContent(`
    <form id="f"><input id="pw" type="password"></form>
    <script>
      window.events = []
      document.getElementById("f").addEventListener("input", e => window.events.push("input:" + e.target.value))
      document.getElementById("f").addEventListener("change", e => window.events.push("change:" + e.target.value))
    </script>`)

  await fillSecret(page.locator("#pw"), "s3cret!")

  assert.equal(await page.locator("#pw").inputValue(), "s3cret!")
  const events = await page.evaluate(() => (window as unknown as Recorded).events)
  assert.deepEqual(events.slice(-2), ["input:s3cret!", "change:s3cret!"])
  assert.equal(await page.evaluate(() => document.activeElement?.id), "pw")
})

test("fillSecret bypasses an instance-level value setter, as React's change tracking needs", async () => {
  await page.setContent(`
    <input id="pw" type="password">
    <script>
      {
        const el = document.getElementById("pw")
        const proto = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value")
        window.trackerWrites = []
        Object.defineProperty(el, "value", {
          configurable: true,
          get() { return proto.get.call(this) },
          set(v) { window.trackerWrites.push(v); proto.set.call(this, v) },
        })
      }
    </script>`)

  await fillSecret(page.locator("#pw"), "s3cret!")

  assert.equal(await page.locator("#pw").inputValue(), "s3cret!")
  // fill("") clears through the same native path, so the tracker only ever
  // sees writes Playwright makes, never the secret.
  const writes = await page.evaluate(() => (window as unknown as Recorded).trackerWrites)
  assert.ok(writes.length <= 1, `instance setter saw ${writes.length} writes`)
  assert.ok(!writes.includes("s3cret!"), "the instance setter saw the secret")
})

// An IdP form often renders the password field disabled until its script is
// ready. The value must land only once the field is enabled, as fill() would.
test("fillSecret waits for a disabled field to become enabled", async () => {
  await page.setContent(`
    <input id="pw" type="password" disabled>
    <script>
      {
        window.events = []
        const el = document.getElementById("pw")
        el.addEventListener("input", e => window.events.push((e.target.disabled ? "disabled:" : "enabled:") + e.target.value))
        setTimeout(() => { el.disabled = false }, 500)
      }
    </script>`)

  await fillSecret(page.locator("#pw"), "s3cret!", { timeout: 5000 })

  assert.equal(await page.locator("#pw").inputValue(), "s3cret!")
  const events = await page.evaluate(() => (window as unknown as Recorded).events)
  assert.ok(!events.some(e => e.startsWith("disabled:")), `an input event fired while disabled: ${events}`)
  assert.equal(events.at(-1), "enabled:s3cret!")
})

test("fillSecret times out on a field that never becomes enabled", async () => {
  await page.setContent(`<input id="pw" type="password" disabled>`)

  await assert.rejects(fillSecret(page.locator("#pw"), "s3cret!", { timeout: 500 }), /Timeout/)
  assert.equal(await page.locator("#pw").inputValue(), "")
})

// A selector such as `label:has-text("Password")` matches the <label>, not
// the input. fill() resolves a label to its control; so must fillSecret.
test("fillSecret fills the control a <label> selector points at", async () => {
  await page.setContent(`
    <label id="by-for" for="pw">Password</label>
    <input id="pw" type="password">
    <label id="wrapping">PIN <input id="pin" type="password"></label>`)

  await fillSecret(page.locator("#by-for"), "s3cret!")
  await fillSecret(page.locator("#wrapping"), "1234")

  assert.equal(await page.locator("#pw").inputValue(), "s3cret!")
  assert.equal(await page.locator("#pin").inputValue(), "1234")
})

// fill("") checks the field once. If the page disables it before the value
// lands, the secret must not be written into it.
test("fillSecret does not write into a field that was disabled after fill('')", async () => {
  await page.setContent(`
    <input id="pw" type="password">
    <script>
      {
        const el = document.getElementById("pw")
        el.addEventListener("focus", () => { el.disabled = true })
      }
    </script>`)

  await assert.rejects(fillSecret(page.locator("#pw"), "s3cret!", { timeout: 2000 }), /disabled or read-only/)
  assert.equal(await page.locator("#pw").inputValue(), "")
})

// The second step resolves the locator again. It must give up within the
// caller's timeout, not Playwright's 30 s default.
test("fillSecret keeps to its timeout when the field disappears after fill('')", async () => {
  // Clearing the old value fires "input" inside fill(""), so the field is gone
  // before the second step starts. A timer here would race that step.
  await page.setContent(`
    <input id="pw" type="password" value="old">
    <script>
      {
        const el = document.getElementById("pw")
        el.addEventListener("input", () => el.remove())
      }
    </script>`)

  const start = Date.now()
  await assert.rejects(fillSecret(page.locator("#pw"), "s3cret!", { timeout: 1000 }), /locator\.evaluate: Timeout/)
  const elapsed = Date.now() - start
  assert.ok(elapsed < 5000, `fillSecret took ${elapsed} ms with a 1000 ms timeout`)
})
