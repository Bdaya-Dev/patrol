// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import type { BrowserContext, Page } from "playwright"

/**
 * On-by-default artifact secret redaction. A `--web-auth-flow` /
 * `--web-auth-flow-module` run types REAL credentials into a real login
 * page, and that page is captured in the SAME screenshot/video the run
 * produces for debugging — nothing masked it before this.
 *
 * Playwright's own `page.screenshot({ mask })` only covers explicit,
 * one-shot screenshot calls: there is no `mask` for the automatic
 * on-failure screenshot (`use.screenshot`'s object form takes only
 * `mode`/`fullPage`/`omitBackground` — confirmed against the installed
 * `playwright-core` type definitions, 2026-10-27), and none for video.
 * Ordinary CSS styling of the matched element (`color`, `background`, a
 * `::after` overlay) is ALSO not a general solution: Flutter's CanvasKit
 * renderer paints real pixels onto one big `<canvas>`, and the DOM node at
 * that screen position (if any — a semantics node, only present once
 * accessibility is enabled) carries no visual content of its own for CSS to
 * touch. Styling it changes nothing about what the canvas keeps painting
 * underneath.
 *
 * What DOES work regardless of renderer: a SEPARATE, newly-created DOM
 * element, absolutely positioned over the matched element's own
 * `getBoundingClientRect()`, with a solid opaque background and a z-index
 * above everything else. That overlay is real, on-screen, composited
 * content — it appears in every screenshot (automatic or manual) and every
 * video frame, because both capture what the browser actually renders, not
 * what any one element's own CSS says. A `requestAnimationFrame` loop keeps
 * each overlay box's position synced to its target (handles scroll, resize,
 * and re-layout) and prunes boxes for elements that disappear.
 *
 * Deliberately does NOT cover `--web-trace`: Playwright's trace records
 * action arguments (e.g. a `fill()` call's string value) and DOM snapshots
 * verbatim, as structured JSON/HTML in the trace archive, not as rendered
 * pixels — there is no supported way to intercept or redact those from
 * inside the page, which is all this overlay technique has access to. A
 * password typed during `--web-auth-flow(-module)` is masked in every
 * screenshot/video but still appears in a `--web-trace` in plaintext.
 * `test.dart` warns when the two are combined.
 *
 * Known limits, also listed in `--web-redact-artifacts`'s help:
 * - A modal `<dialog>` or a popover in the browser's top layer is drawn above
 *   every z-index, so above the mask too.
 * - `querySelectorAll` doesn't look inside shadow roots, so an element there
 *   is not matched.
 * - The mask is placed on the next animation frame. A page that paints a
 *   secret on its very first frame can show it in that one video frame.
 */

export const DEFAULT_SENSITIVE_SELECTORS = ['input[type="password"]']
export const DEFAULT_REDACT_COLOR = "#FF00FF"

/**
 * Merges [customSelectorsJson] (a JSON array of CSS selector strings, or
 * undefined) with [DEFAULT_SENSITIVE_SELECTORS]. Malformed JSON throws —
 * matches this codebase's existing fail-fast posture for malformed
 * `--web-*` JSON options (see `envJson` in playwright.config.ts) rather
 * than silently running with fewer selectors than the caller asked for.
 */
export function parseRedactSelectors(customSelectorsJson: string | undefined): string[] {
  if (!customSelectorsJson) {
    return [...DEFAULT_SENSITIVE_SELECTORS]
  }

  let parsed: unknown
  try {
    parsed = JSON.parse(customSelectorsJson)
  } catch (err) {
    throw new Error(`PATROL_WEB_REDACT_SELECTORS must be a valid JSON array of strings: ${String(err)}`)
  }

  if (!Array.isArray(parsed) || !parsed.every(entry => typeof entry === "string")) {
    throw new Error("PATROL_WEB_REDACT_SELECTORS must be a JSON array of strings")
  }

  // Dedupe while preserving the defaults-first order — a caller-repeated
  // default is a no-op, not a second overlay drawn on the same element.
  return [...new Set([...DEFAULT_SENSITIVE_SELECTORS, ...(parsed as string[])])]
}

/**
 * Validates every entry in [selectors] as real CSS by asking the PAGE to try
 * `querySelectorAll` on each one individually (document.querySelectorAll
 * throws SyntaxError on invalid selector syntax regardless of what's in the
 * DOM — this works even on `about:blank`, before any real navigation).
 *
 * Throws, naming every invalid entry, if any selector is malformed — this is
 * the fail-fast behaviour `test.spec.ts`'s own comment already promises
 * ("a malformed --web-redact-selector must break the run loudly"), which
 * nothing previously enforced: a bad selector used to reach the page and
 * silently disable ALL masking there (see [installSensitiveRedaction]'s own
 * per-selector querying for the second half of that fix).
 */
export async function validateSelectorsOrThrow(page: Page, selectors: string[]): Promise<void> {
  const invalid = await page.evaluate(selectors => {
    const bad: string[] = []
    for (const selector of selectors) {
      try {
        document.querySelectorAll(selector)
      } catch (err) {
        bad.push(`"${selector}" (${String(err)})`)
      }
    }
    return bad
  }, selectors)

  if (invalid.length > 0) {
    throw new Error(
      `--web-redact-selector contains invalid CSS selector(s): ${invalid.join(", ")}. ` +
        "Fix or remove the invalid entry/entries -- a malformed selector must break the run, " +
        "not silently disable redaction for the valid ones.",
    )
  }
}

/**
 * Rejects a [maskColor] that is not a valid, fully opaque CSS colour. A
 * translucent mask would let the secret show through in every capture.
 * Checked in the page, so it accepts exactly what the overlay's
 * `background-color` accepts.
 */
export async function validateMaskColorOrThrow(page: Page, maskColor: string): Promise<void> {
  const computed = await page.evaluate(color => {
    const probe = document.createElement("div")
    probe.style.backgroundColor = color
    if (!probe.style.backgroundColor) {
      return null
    }
    document.documentElement.appendChild(probe)
    const value = getComputedStyle(probe).backgroundColor
    probe.remove()
    return value
  }, maskColor)

  if (computed === null || !isOpaqueComputedColor(computed)) {
    throw new Error(
      `--web-redact-color must be a fully opaque CSS colour, got "${maskColor}"` +
        (computed === null ? " (not a colour)" : ` (computes to ${computed})`),
    )
  }
}

/**
 * Whether a computed `background-color` value is fully opaque. Chrome reports
 * `rgb(r, g, b)` for opaque sRGB colours, `rgba(r, g, b, a)` otherwise, and
 * `color(space c1 c2 c3 / a)` for other colour spaces.
 */
export function isOpaqueComputedColor(computed: string): boolean {
  const value = computed.trim()
  const rgba = /^rgba\(.*,\s*([\d.]+)\s*\)$/.exec(value)
  if (rgba) {
    return Number(rgba[1]) >= 1
  }
  const slash = /\/\s*([\d.]+%?)\s*\)$/.exec(value)
  if (slash) {
    const alpha = slash[1].endsWith("%") ? Number(slash[1].slice(0, -1)) / 100 : Number(slash[1])
    return alpha >= 1
  }
  return /^(rgb|color|lab|lch|oklab|oklch|hsl|hwb)\(/.test(value)
}

/**
 * Contexts whose redaction init script is registered or being registered. In
 * "page" isolation mode every test opens its page in one shared context; the
 * script goes in once. A registration that fails is removed again, so the
 * next test retries it instead of running unmasked.
 */
const installedContexts = new WeakMap<BrowserContext, Promise<void>>()

/**
 * Installs the redaction overlay on every page of [page]'s browser context.
 *
 * The script is registered with `context.addInitScript`, so it runs on every
 * page the context opens later (the test's own page, `openNewPage`, a
 * `window.open` popup), in every frame of those pages, and again after each
 * navigation or reload. A page that already shows a document when this is
 * called (the attached Chrome of `patrol develop`, or a page that navigated
 * earlier) gets the overlay right away as well, in each of its frames,
 * because init scripts only run on the next navigation.
 *
 * Fails closed: if the overlay can't be installed, this throws, and the test
 * fails instead of recording unmasked pixels.
 *
 * A no-op when [selectors] is empty (`--no-web-redact-artifacts`): nothing is
 * registered at all.
 */
export async function installSensitiveRedaction(
  page: Page,
  options: { selectors: string[]; maskColor: string },
): Promise<void> {
  const { selectors, maskColor } = options
  if (selectors.length === 0) {
    return
  }

  await validateSelectorsOrThrow(page, selectors)
  await validateMaskColorOrThrow(page, maskColor)

  const context = page.context()
  let registration = installedContexts.get(context)
  if (!registration) {
    const added = context.addInitScript(redactionOverlay, { selectors, maskColor }).then(() => undefined)
    added.catch(() => installedContexts.delete(context))
    installedContexts.set(context, added)
    registration = added
  }
  await registration

  // Frames that already show a document. A frame that detaches meanwhile has
  // nothing left to mask; any other failure is thrown.
  for (const frame of page.frames()) {
    if (frame.url() === "about:blank" && frame === page.mainFrame()) {
      continue
    }
    try {
      await frame.evaluate(redactionOverlay, { selectors, maskColor })
    } catch (err) {
      if (!frame.isDetached()) {
        throw err
      }
    }
  }
}

/**
 * Runs inside the page: keeps one opaque box over each element that matches
 * [selectors], every animation frame. Must stay self-contained, because
 * Playwright serialises it into the page.
 */
function redactionOverlay({ selectors, maskColor }: { selectors: string[]; maskColor: string }): void {
  const HOST_ID = "__patrol_redaction_host__"
  const state = window as unknown as { __patrolRedactionInstalled__?: boolean }
  // The init script and an immediate evaluate can both reach one document.
  // One loop per document is enough.
  if (state.__patrolRedactionInstalled__) {
    return
  }
  state.__patrolRedactionInstalled__ = true

  function ensureHost(): HTMLElement {
    let host = document.getElementById(HOST_ID)
    if (!host) {
      host = document.createElement("div")
      host.id = HOST_ID
      // Fixed, full-viewport, non-interactive container for the overlay
      // boxes (each box is `position: fixed` itself, so this element's own
      // box model only matters for hosting them).
      host.style.position = "fixed"
      host.style.top = "0"
      host.style.left = "0"
      host.style.width = "0"
      host.style.height = "0"
      host.style.pointerEvents = "none"
      // Above any reasonable app content, including a single CanvasKit
      // canvas (which does not set z-index itself).
      host.style.zIndex = "2147483647"
      document.documentElement.appendChild(host)
    }
    return host
  }

  function sync() {
    const host = ensureHost()
    // Query each selector separately, not joined into one querySelectorAll
    // call: one bad entry must never stop masking for the valid ones,
    // including the default password selector. validateSelectorsOrThrow
    // rejects a malformed selector before this script is registered; this is
    // a second line of defence.
    const seen = new Set<Element>()
    const matched: Element[] = []
    for (const selector of selectors) {
      try {
        for (const el of Array.from(document.querySelectorAll(selector))) {
          // The host and its boxes are not app content. A broad selector
          // such as `div` would otherwise match the boxes and add a box for
          // each of them every frame.
          if (host.contains(el) || seen.has(el)) {
            continue
          }
          seen.add(el)
          matched.push(el)
        }
      } catch {
        // Validated upfront. Never let it crash the app under test or block
        // the other selectors.
      }
    }

    // One box per matched element, reused across frames by index.
    matched.forEach((el, index) => {
      const rect = el.getBoundingClientRect()
      let box = host.children[index] as HTMLDivElement | undefined
      if (!box) {
        box = document.createElement("div")
        box.style.position = "fixed"
        box.style.backgroundColor = maskColor
        host.appendChild(box)
      }
      const visible = rect.width > 0 && rect.height > 0
      box.style.display = visible ? "block" : "none"
      if (visible) {
        box.style.left = `${rect.left}px`
        box.style.top = `${rect.top}px`
        box.style.width = `${rect.width}px`
        box.style.height = `${rect.height}px`
      }
    })

    // Remove boxes left over from elements that went away since the last
    // frame (a dialog closed, for example).
    while (host.children.length > matched.length) {
      const last = host.lastElementChild
      if (!last) break
      host.removeChild(last)
    }

    requestAnimationFrame(sync)
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", () => requestAnimationFrame(sync))
  } else {
    requestAnimationFrame(sync)
  }
}
