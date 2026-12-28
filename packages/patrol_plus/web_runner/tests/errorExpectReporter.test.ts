import { test, mock } from "node:test"
import assert from "node:assert/strict"
import type { TestCase } from "@playwright/test/reporter"

import ErrorExpectReporter from "./errorExpectReporter.ts"
import { assertNoUnexpectedViolations, parseExpectedErrors } from "./errorGate.ts"

const raw = JSON.stringify([
  { test: "download", endpoint: "/download", status: 404 },
  { test: "download", endpoint: "/upload", status: 500 },
])
const url = "https://example.test/download"

function run(status: "passed" | "interrupted", detection = "true"): string[] {
  process.env.PATROL_WEB_ERROR_DETECTION = detection
  process.env.PATROL_WEB_ERROR_EXPECT = raw
  const testInfo = { title: "download", tags: [], annotations: [] }
  assertNoUnexpectedViolations(
    [{ kind: "response", detail: `404 GET ${url}`, url, status: 404 }],
    parseExpectedErrors(raw),
    testInfo,
  )
  const reporter = new ErrorExpectReporter()
  reporter.onTestEnd(testInfo as unknown as TestCase)
  const written: string[] = []
  const stderr = mock.method(process.stderr, "write", (line: string) => written.push(line) > 0)
  reporter.onEnd({ status })
  stderr.mock.restore()
  return written
}

test("warns once, naming the entry that matched nothing", () => {
  const written = run("passed")
  assert.equal(written.length, 1)
  assert.match(written[0], /"endpoint":"\/upload","status":500\} matched no response/)
})

test("says nothing about an interrupted run or with error detection off", () => {
  assert.deepEqual(run("interrupted"), [])
  assert.deepEqual(run("passed", "false"), [])
})
