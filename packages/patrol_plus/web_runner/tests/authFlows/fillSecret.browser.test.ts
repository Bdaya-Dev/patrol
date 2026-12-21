// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import assert from "node:assert/strict"
import { after, before, test } from "node:test"
import { chromium, type Browser, type Page } from "playwright"
import { fillSecret } from "./fillSecret.ts"

let browser: Browser
let page: Page

before(async () => {
  browser = await chromium.launch()
  page = await browser.newPage()
})

after(async () => {
  await browser.close()
})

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
  assert.deepEqual(await page.evaluate(() => (window as unknown as { events: string[] }).events), [
    "input:s3cret!",
    "change:s3cret!",
  ])
  assert.equal(await page.evaluate(() => document.activeElement?.id), "pw")
})

test("fillSecret bypasses an instance-level value setter, as React's change tracking needs", async () => {
  await page.setContent(`
    <input id="pw" type="password">
    <script>
      const el = document.getElementById("pw")
      const proto = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value")
      window.trackerWrites = 0
      Object.defineProperty(el, "value", {
        configurable: true,
        get() { return proto.get.call(this) },
        set(v) { window.trackerWrites++; proto.set.call(this, v) },
      })
    </script>`)

  await fillSecret(page.locator("#pw"), "s3cret!")

  assert.equal(await page.locator("#pw").inputValue(), "s3cret!")
  assert.equal(await page.evaluate(() => (window as unknown as { trackerWrites: number }).trackerWrites), 0)
})
