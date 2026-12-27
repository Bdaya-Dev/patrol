import assert from "node:assert/strict"
import { test } from "node:test"
import type { Locator, Page } from "playwright"
import {
  createCanvasKitSemanticsCache,
  enableCanvasKitSemantics,
  enableCanvasKitSemanticsCached,
} from "./canvasKitSemantics.ts"

/**
 * Flutter 3.50's web engine removes `<flt-semantics-placeholder>` as soon as
 * semantics turn on by any other route (the framework's first semantics update,
 * `ensureSemantics()`, a screen reader). `locator.waitFor({ state: "attached" })`
 * can therefore succeed and the element be gone before `dispatchEvent` looks it
 * up. Playwright's `dispatchEvent` then waits for the locator with no bound of
 * its own, so only the test timeout (15 minutes in the patrol web runner) ends
 * it. That was the page-setup timeout seen on oidc's web job (CI run
 * 51061815579, "locator.dispatchEvent: Test timeout of 900000ms exceeded").
 *
 * These tests model exactly that Playwright contract: `dispatchEvent` on a
 * vanished locator settles only when the caller passed a `timeout`.
 */

type Behavior = {
  /** The placeholder is attached when `waitFor` runs. */
  placeholderAttached: boolean
  /** The placeholder is gone by the time `dispatchEvent` looks it up. */
  vanishesBeforeClick: boolean
  /** What the semantics DOM query answers before the placeholder logic runs. */
  semanticsOnInitially: boolean
  /** What the semantics DOM query answers after the placeholder vanished. */
  semanticsOnAfterVanish: boolean
}

function fakePage(
  behavior: Behavior,
  counts: { locatorCalls: number; dispatchTimeouts: Array<number | undefined> },
): Page {
  let vanished = false
  const locator = {
    waitFor: async () => {
      if (!behavior.placeholderAttached) {
        throw new Error("locator.waitFor: Timeout exceeded")
      }
      if (behavior.vanishesBeforeClick) {
        vanished = true
      }
    },
    dispatchEvent: (_type: string, _init?: unknown, options?: { timeout?: number }) => {
      counts.dispatchTimeouts.push(options?.timeout)
      if (!vanished) {
        return Promise.resolve()
      }
      // Playwright waits for the (missing) element; only a timeout ends it.
      if (typeof options?.timeout === "number") {
        return new Promise<void>((_, reject) =>
          setTimeout(
            () => reject(new Error(`locator.dispatchEvent: Timeout ${options.timeout}ms exceeded.`)),
            options.timeout,
          ),
        )
      }
      return new Promise<void>(() => {})
    },
  } as unknown as Locator
  return {
    locator: () => {
      counts.locatorCalls++
      return locator
    },
    evaluate: async () => (vanished ? behavior.semanticsOnAfterVanish : behavior.semanticsOnInitially),
  } as unknown as Page
}

/** Fails the test instead of hanging it, which is what the bug looked like. */
async function settlesWithin<T>(ms: number, promise: Promise<T>): Promise<T> {
  let timer: NodeJS.Timeout | undefined
  const watchdog = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new Error(`did not settle within ${ms}ms (the unbounded dispatchEvent hang)`)), ms)
  })
  try {
    return await Promise.race([promise, watchdog])
  } finally {
    clearTimeout(timer)
  }
}

test("placeholder removed between waitFor and click, semantics on: returns true within the budget", async () => {
  const counts = { locatorCalls: 0, dispatchTimeouts: [] as Array<number | undefined> }
  const page = fakePage(
    { placeholderAttached: true, vanishesBeforeClick: true, semanticsOnInitially: false, semanticsOnAfterVanish: true },
    counts,
  )

  const enabled = await settlesWithin(2000, enableCanvasKitSemantics(page, 50))

  assert.equal(enabled, true)
  assert.deepEqual(counts.dispatchTimeouts, [50], "dispatchEvent must be given the same budget as waitFor")
})

test("placeholder removed between waitFor and click, semantics still off: returns false within the budget", async () => {
  const counts = { locatorCalls: 0, dispatchTimeouts: [] as Array<number | undefined> }
  const page = fakePage(
    {
      placeholderAttached: true,
      vanishesBeforeClick: true,
      semanticsOnInitially: false,
      semanticsOnAfterVanish: false,
    },
    counts,
  )

  const enabled = await settlesWithin(2000, enableCanvasKitSemantics(page, 50))

  assert.equal(enabled, false)
})

test("semantics already on when called: returns true without waiting for a placeholder", async () => {
  const counts = { locatorCalls: 0, dispatchTimeouts: [] as Array<number | undefined> }
  const page = fakePage(
    {
      placeholderAttached: false,
      vanishesBeforeClick: false,
      semanticsOnInitially: true,
      semanticsOnAfterVanish: true,
    },
    counts,
  )

  const started = Date.now()
  const enabled = await settlesWithin(2000, enableCanvasKitSemantics(page, 60_000))

  assert.equal(enabled, true)
  assert.equal(counts.locatorCalls, 0, "no placeholder probe when semantics are already on")
  assert.ok(Date.now() - started < 1000, "must not pay the placeholder timeout")
})

test("a page that cannot be queried counts as semantics off, not as a crash", async () => {
  const counts = { locatorCalls: 0, dispatchTimeouts: [] as Array<number | undefined> }
  const page = {
    ...fakePage(
      {
        placeholderAttached: false,
        vanishesBeforeClick: false,
        semanticsOnInitially: false,
        semanticsOnAfterVanish: false,
      },
      counts,
    ),
    evaluate: async () => {
      throw new Error("Execution context was destroyed")
    },
  } as unknown as Page

  assert.equal(await settlesWithin(2000, enableCanvasKitSemantics(page, 20)), false)
})

test("the per-worker cache records an already-on page as supported, so later tests still re-apply the click", async () => {
  const counts = { locatorCalls: 0, dispatchTimeouts: [] as Array<number | undefined> }
  const page = fakePage(
    { placeholderAttached: true, vanishesBeforeClick: true, semanticsOnInitially: false, semanticsOnAfterVanish: true },
    counts,
  )
  const cache = createCanvasKitSemanticsCache()

  assert.equal(await settlesWithin(2000, enableCanvasKitSemanticsCached(page, cache, 50)), true)
  assert.equal(cache.determined, true)
  assert.equal(cache.supported, true)
})
