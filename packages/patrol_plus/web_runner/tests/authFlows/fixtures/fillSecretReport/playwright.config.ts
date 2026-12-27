// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
// Used only by tests/authFlows/fillSecret.report.test.ts.
import { defineConfig } from "@playwright/test"

export default defineConfig({
  testDir: ".",
  testMatch: "fillSecret.spec.ts",
  reporter: [["./stepTitleReporter.ts"]],
  use: { headless: true },
})
