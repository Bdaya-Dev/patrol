// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
// Used only by tests/authFlows/fillSecret.report.test.ts. Records the title of
// every step Playwright reports, which is what the html reporter shows.
import * as fs from "node:fs"
import type { Reporter, TestStep } from "@playwright/test/reporter"

export default class StepTitleReporter implements Reporter {
  private titles: string[] = []
  private failures: string[] = []

  onStepBegin(_test: unknown, _result: unknown, step: TestStep): void {
    this.titles.push(step.title)
  }

  onTestEnd(_test: unknown, result: { status: string; error?: { message?: string } }): void {
    if (result.status !== "passed") this.failures.push(result.error?.message ?? result.status)
  }

  onEnd(): void {
    fs.writeFileSync(process.env.STEP_TITLES_FILE!, JSON.stringify({ titles: this.titles, failures: this.failures }))
  }
}
