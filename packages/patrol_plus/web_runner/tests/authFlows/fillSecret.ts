// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import type { Locator } from "playwright"

/**
 * Types [value] into the input [locator] points at without putting [value]
 * into a Playwright step title.
 *
 * `locator.fill(value)` records a step titled `Fill "<value>"`, and the html
 * reporter keeps every step, so a password filled that way shows up in plain
 * text in `playwright-report/` (under "Before Hooks" for the auth prelude).
 *
 * This first calls `locator.fill("")`. That gives the same actionability
 * checks as a real fill (attached, visible, enabled, editable, with retries
 * until [options.timeout]), focuses the field, clears it, and resolves a
 * `<label>` to the control it labels, all under a step titled `Fill ""`.
 * Then it sets [value] on that same resolved control from inside the page,
 * which Playwright records as "Evaluate", with no arguments in the title.
 *
 * The value goes through the prototype's own `value` setter rather than
 * `el.value = ...`, so frameworks that wrap the instance setter to track
 * changes (React does) still see a change, then `input` and `change` fire,
 * bubbling, like a user edit.
 */
export async function fillSecret(locator: Locator, value: string, options: { timeout?: number } = {}): Promise<void> {
  const start = Date.now()
  await locator.fill("", { timeout: options.timeout })
  // evaluate() resolves the locator again, so it gets what is left of the
  // caller's timeout, at least 1 ms because Playwright reads 0 as "no timeout".
  // A caller who passed 0 or nothing asked for that, so it passes through.
  const remaining = options.timeout ? Math.max(1, options.timeout - (Date.now() - start)) : options.timeout
  await locator.evaluate(
    (element, secret) => {
      // Resolve the element the way Playwright's fill() did: a <label> (or an
      // element inside one) targets its labelled control.
      let target: Element = element
      if (!(target instanceof HTMLInputElement || target instanceof HTMLTextAreaElement)) {
        const label = target instanceof HTMLLabelElement ? target : target.closest("label")
        if (label?.control) {
          target = label.control
        }
      }
      if (!(target instanceof HTMLInputElement || target instanceof HTMLTextAreaElement)) {
        throw new Error("fillSecret: the locator does not resolve to an <input> or <textarea>")
      }
      // fill("") checked the field was enabled and editable, but the page may
      // have changed it since. A user couldn't type into it now, so neither
      // does this.
      if (target.disabled || target.readOnly) {
        throw new Error("fillSecret: the field became disabled or read-only before the value was set")
      }
      const prototype =
        target instanceof HTMLTextAreaElement ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype
      const setter = Object.getOwnPropertyDescriptor(prototype, "value")?.set
      if (setter) {
        setter.call(target, secret)
      } else {
        target.value = secret
      }
      target.dispatchEvent(new Event("input", { bubbles: true }))
      target.dispatchEvent(new Event("change", { bubbles: true }))
    },
    value,
    { timeout: remaining },
  )
}
