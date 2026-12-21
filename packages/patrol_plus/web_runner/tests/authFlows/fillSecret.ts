// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import type { Locator } from "playwright"

/**
 * Types [value] into the input [locator] points at without putting [value]
 * into a Playwright step title.
 *
 * `locator.fill(value)` records a step titled `Fill "<value>"`, and the html
 * reporter keeps every step, so a password filled that way shows up in plain
 * text in `playwright-report/` (under "Before Hooks" for the auth prelude).
 * This waits for the element, focuses it, and sets the value from inside the
 * page, which records only "Focus" and "Evaluate" steps.
 *
 * The value goes through `HTMLInputElement.prototype`'s own `value` setter
 * rather than `el.value = ...`, so frameworks that wrap the instance setter to
 * track changes (React does) still see a change, then `input` and `change`
 * fire, bubbling, like a user edit.
 */
export async function fillSecret(locator: Locator, value: string, options: { timeout?: number } = {}): Promise<void> {
  await locator.waitFor({ state: "visible", timeout: options.timeout })
  await locator.focus({ timeout: options.timeout })
  await locator.evaluate((element, secret) => {
    const input = element as HTMLInputElement
    const prototype = input instanceof HTMLTextAreaElement ? HTMLTextAreaElement.prototype : HTMLInputElement.prototype
    const setter = Object.getOwnPropertyDescriptor(prototype, "value")?.set
    if (setter) {
      setter.call(input, secret)
    } else {
      input.value = secret
    }
    input.dispatchEvent(new Event("input", { bubbles: true }))
    input.dispatchEvent(new Event("change", { bubbles: true }))
  }, value)
}
