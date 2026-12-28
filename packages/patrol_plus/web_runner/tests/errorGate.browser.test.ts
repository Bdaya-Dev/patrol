// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import assert from "node:assert/strict"
import { test } from "node:test"
import { chromium } from "playwright"
import { attachErrorGate, removeExpected } from "./errorGate.ts"
import type { ErrorViolation } from "./errorGate.ts"

const ORIGIN = "http://app.example.test"

/** The violations a real Chromium page records while it fetches [paths], all answered with 404. */
async function violationsOfFetching(paths: string[]): Promise<ErrorViolation[]> {
  const browser = await chromium.launch()
  try {
    const page = await browser.newPage()
    await page.route("**/*", route => {
      const isDocument = route.request().resourceType() === "document"
      return route.fulfill({ status: isDocument ? 200 : 404, contentType: "text/html", body: "" })
    })
    await page.goto(ORIGIN)
    const gate = attachErrorGate(page, { enabled: true, allowlist: [] })
    const mirrors = paths.map(() => page.waitForEvent("console"))
    await page.evaluate(urls => Promise.all(urls.map(url => fetch(url))), paths)
    await Promise.all(mirrors)
    return gate.violations
  } finally {
    await browser.close()
  }
}

// The console text has no URL, so this rests on Chromium reporting it as the
// message's location.
test("removeExpected: in Chromium, only the expected endpoint's response and mirror are consumed", async () => {
  const violations = await violationsOfFetching(["/fn/download?id=1", "/fn/upload"])
  assert.equal(violations.length, 4)

  const left = removeExpected(violations, [{ test: "(1)", endpoint: "download", status: 404 }], {
    title: "files (1)",
    tags: [],
  })

  assert.deepEqual(
    left.map(v => v.url),
    [`${ORIGIN}/fn/upload`, `${ORIGIN}/fn/upload`],
  )
  assert.deepEqual(left.map(v => v.kind).sort(), ["console(console.error)", "response"])
})
