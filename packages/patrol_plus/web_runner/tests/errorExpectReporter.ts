// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import type { FullResult, Reporter, TestCase } from "@playwright/test/reporter"
import { EXPECTED_ERROR_USED, parseExpectedErrors } from "./errorGate.ts"

/**
 * Warns about each PATROL_WEB_ERROR_EXPECT entry that no test of the run
 * needed, which would otherwise pass unnoticed. It never fails the run. A
 * response --web-error-allow covers is dropped before the entries see it.
 */
export default class ErrorExpectReporter implements Reporter {
  private readonly used = new Set<string>()

  printsToStdio(): boolean {
    return false
  }

  onTestEnd(test: TestCase): void {
    for (const { type, description } of test.annotations) {
      if (type === EXPECTED_ERROR_USED && description !== undefined) this.used.add(description)
    }
  }

  onEnd(result: Pick<FullResult, "status">): void {
    // An interrupted run didn't get to every test.
    if (result.status === "interrupted" || result.status === "timedout") return
    if (process.env.PATROL_WEB_ERROR_DETECTION !== "true") return
    parseExpectedErrors(process.env.PATROL_WEB_ERROR_EXPECT).forEach((entry, i) => {
      if (this.used.has(String(i))) return
      // stderr, which `patrol test` always prints.
      process.stderr.write(
        `Warning: the --web-error-expect entry ${JSON.stringify(entry)} was not needed in this run.\n`,
      )
    })
  }
}
