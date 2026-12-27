// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
// Used only by tests/authFlows/fillSecret.report.test.ts.
import { expect, test } from "@playwright/test"
import { fillSecret } from "../../fillSecret.ts"

test("fills a password the way the auth prelude does", async ({ page }) => {
  await page.setContent(`<label for="pw">Password</label><input id="pw" type="password"><input id="control">`)
  await fillSecret(page.locator("label"), "FILLSECRET-VALUE-7f3a")
  // Control: a plain fill() on another field, so the reporter is known to
  // see fill values at all.
  await page.locator("#control").fill("PLAINFILL-VALUE-9c1d")
  await expect(page.locator("#pw")).toHaveValue("FILLSECRET-VALUE-7f3a")
})
