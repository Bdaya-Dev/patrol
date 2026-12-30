import type { ConsoleMessage, Page, Request, Response } from "playwright"

/**
 * F-B — web error gate. Promotes the harness's console/pageerror observation
 * (previously log-only, see setupPage in test.spec.ts) into a hard test
 * assertion, ported from the four channels of the `.mjs` visual-review stack's
 * `flows/error-surfacing.mjs`:
 *
 *   - console  — a Dart `Logger` record at SEVERE/SHOUT rendered to the
 *                browser console, OR a genuine `console.error` call.
 *   - pageerror     — an uncaught JS exception that escaped to `window`.
 *   - requestfailed — a network request that never completed (DNS/conn/abort),
 *                     excluding `ERR_ABORTED` (routine for SPA navigations that
 *                     supersede an in-flight fetch).
 *   - response      — an HTTP response with status >= 400, excluding `.map`
 *                     and `favicon.ico` noise from the static dev server.
 *
 * Unlike the app-specific `.mjs` version, this fork-level port does not
 * hardcode Invora's localized toast text — callers allowlist expected error
 * substrings via [ErrorGateConfig.allowlist] instead (`--web-error-allow` /
 * `PATROL_WEB_ERROR_ALLOW`).
 */

export type ErrorGateConfig = {
  /** Master switch. When false, [attachErrorGate] attaches no listeners. */
  enabled: boolean
  /**
   * Allowlist of substrings (case-insensitive). A detected error whose
   * detail text contains any entry is ignored rather than recorded as a
   * violation.
   */
  allowlist: string[]
}

export type ErrorViolation = {
  /** Which channel produced this violation: console(...), pageerror, requestfailed, response. */
  kind: string
  /** Human-readable detail text, truncated to keep failure messages readable. */
  detail: string
  /**
   * The URL of the response, or the resource a console message is about
   * (the browser reports it beside the text). Not truncated like [detail].
   */
  url?: string
  /** The response status; only set on `response` violations. */
  status?: number
}

export type ErrorGateHandle = {
  /** Violations recorded so far. Mutated in place as events arrive. */
  violations: ErrorViolation[]
  /** Removes all listeners this gate attached to the page. */
  dispose: () => void
}

/**
 * Parses a comma-separated allowlist (the value of --web-error-allow /
 * PATROL_WEB_ERROR_ALLOW) into a normalised array: trimmed, with empties
 * dropped. Case is preserved on the returned entries — matching in
 * [isAllowlisted] is case-insensitive regardless.
 */
export function parseAllowList(raw: string | undefined): string[] {
  if (!raw) return []
  return raw
    .split(",")
    .map(entry => entry.trim())
    .filter(entry => entry.length > 0)
}

/**
 * True when [detail] contains any [allowlist] entry, case-insensitively.
 */
export function isAllowlisted(detail: string, allowlist: string[]): boolean {
  if (allowlist.length === 0) return false
  const lower = detail.toLowerCase()
  return allowlist.some(entry => lower.includes(entry.toLowerCase()))
}

// Dart `package:logging` level names at or above SEVERE. The bdaya-style
// logging handler used across Bdaya/Invora Flutter apps renders the level as
// `[${record.level.name}]`, so these appear as `[SEVERE]` / `[SHOUT]` in the
// console text. This is a generic Dart-logging convention, not app-specific.
const DART_ERROR_LEVELS = ["SEVERE", "SHOUT"]

// A bracketed Dart log level like `[SEVERE]` / `[WARNING]` anywhere in the line.
const LEVEL_TOKEN = /\[(SHOUT|SEVERE|WARNING|INFO|CONFIG|FINE|FINER|FINEST|ALL)\]/

/**
 * Classifies ONE console record. Returns a short tag explaining why the
 * record is treated as an error, or null when it is not one.
 *
 *   type — the Playwright ConsoleMessage type ('error', 'warning', 'log', …).
 *   text — the rendered console text (joined args).
 */
export function classifyConsole(type: string, text: string): string | null {
  const t = text || ""
  const lvl = t.match(LEVEL_TOKEN)
  if (lvl && DART_ERROR_LEVELS.includes(lvl[1])) return `dart:${lvl[1]}`
  // A genuine console.error is an error, unless it's carrying an explicitly
  // lower Dart level (e.g. a WARNING the engine routed to stderr).
  if (type === "error" && !(lvl && !DART_ERROR_LEVELS.includes(lvl[1]))) return "console.error"
  return null
}

/**
 * Attaches the four error-surfacing channels to [page] and collects
 * violations (after allowlist filtering) into the returned handle. When
 * [config.enabled] is false, no listeners are attached and the returned
 * `violations` array stays empty for the page's lifetime.
 */
export function attachErrorGate(page: Page, config: ErrorGateConfig): ErrorGateHandle {
  const violations: ErrorViolation[] = []

  if (!config.enabled) {
    return { violations, dispose: () => {} }
  }

  const record = (kind: string, rawDetail: string, source: Pick<ErrorViolation, "url" | "status"> = {}) => {
    const detail = rawDetail.replace(/\s+/g, " ").trim().slice(0, 600)
    if (isAllowlisted(detail, config.allowlist)) return
    violations.push({ kind, detail, ...source })
  }

  const onConsole = (message: ConsoleMessage) => {
    const tag = classifyConsole(message.type(), message.text())
    if (!tag) return
    const { url } = message.location()
    record(`console(${tag})`, message.text(), url ? { url } : {})
  }

  const onPageError = (error: Error) => {
    record("pageerror", error.stack ?? error.message)
  }

  const onRequestFailed = (request: Request) => {
    const failureText = request.failure()?.errorText ?? "failed"
    // Chromium reports ERR_ABORTED for navigations an SPA supersedes — routine
    // for a Flutter app (route change cancels the prior fetch), not an error.
    if (/ERR_ABORTED/i.test(failureText)) return
    record("requestfailed", `${request.method()} ${request.url()} -> ${failureText}`)
  }

  const onResponse = (response: Response) => {
    const status = response.status()
    if (status < 400) return
    const url = response.url()
    // Source-map and favicon 404s on the static dev server are noise, not app
    // errors — the served bundle strips .map files and may lack a favicon.
    if (/\.map(\?|$)/.test(url) || /favicon\.ico(\?|$)/.test(url)) return
    record("response", `${status} ${response.request().method()} ${url}`, { url, status })
  }

  page.on("console", onConsole)
  page.on("pageerror", onPageError)
  page.on("requestfailed", onRequestFailed)
  page.on("response", onResponse)

  const dispose = () => {
    page.off("console", onConsole)
    page.off("pageerror", onPageError)
    page.off("requestfailed", onRequestFailed)
    page.off("response", onResponse)
  }

  return { violations, dispose }
}

/**
 * Throws when [violations] is non-empty, with a message listing every
 * recorded violation. Intended to run after a test body completes so the
 * throw fails that test (see the `page` fixture teardown in test.spec.ts).
 */
export function assertNoViolations(violations: ErrorViolation[]): void {
  if (violations.length === 0) return
  const summary = violations.map(v => `  - ${v.kind}: ${v.detail}`).join("\n")
  throw new Error(
    `Web error gate: ${violations.length} unexpected browser error(s) detected:\n${summary}\n` +
      "Allowlist expected errors via --web-error-allow / PATROL_WEB_ERROR_ALLOW.",
  )
}

/**
 * An expected web error scoped to ONE test: a response with [status] from
 * [endpoint], received while the test named by [test] runs. That response and
 * the browser's console mirror of it ("Failed to load resource: the server
 * responded with a status of <n> ...") are both consumed. Nothing else is
 * allowed by the entry.
 *
 *   test     - a tag of the test, or a part of its title. A value starting
 *              with "@" only matches a whole tag.
 *   endpoint - the end of the URL path, in whole segments ("download",
 *              "/fn/download"), or a full URL without its query. "*" stands
 *              for any part of one segment ("files/*"). The endpoint never
 *              looks at the query string.
 *   query    - optional: parameters the response URL must carry. Each named
 *              parameter has to appear once, and its whole decoded value has
 *              to match ("*" stands for any text). Other parameters are free.
 */
export type ExpectedWebError = {
  test: string
  endpoint: string
  status: number
  query?: Record<string, string>
}

const EXPECTED_ERROR_KEYS = ["test", "endpoint", "status", "query"]

/** True when [pattern] still names something once its wildcards are gone. */
function isSpecific(pattern: unknown): pattern is string {
  return typeof pattern === "string" && pattern.replaceAll("*", "") !== ""
}

function isQueryRule(query: unknown): query is Record<string, string> {
  if (typeof query !== "object" || query === null || Array.isArray(query)) return false
  const patterns = Object.values(query)
  return patterns.length > 0 && patterns.every(isSpecific)
}

/** The title and tags of one test. */
export type TestIdentity = {
  title: string
  tags: readonly string[]
}

/**
 * Parses PATROL_WEB_ERROR_EXPECT (--web-error-expect): a JSON array of
 * `{ "test": string, "endpoint": string, "status": number, "query"?: object }`.
 * Throws on malformed input, so a typo never silently changes what is allowed.
 */
export function parseExpectedErrors(raw: string | undefined): ExpectedWebError[] {
  if (!raw || raw.trim() === "") return []
  const parsed: unknown = JSON.parse(raw)
  if (!Array.isArray(parsed)) throw new Error("PATROL_WEB_ERROR_EXPECT must be a JSON array")
  return parsed.map((e: unknown, i) => {
    const entry = (e ?? {}) as { test?: unknown; endpoint?: unknown; status?: unknown; query?: unknown }
    const { test, endpoint, status, query } = entry
    // A misspelt "query" would otherwise widen the entry without a word.
    const unknown = Object.keys(entry).filter(key => !EXPECTED_ERROR_KEYS.includes(key))
    if (unknown.length > 0) {
      throw new Error(`PATROL_WEB_ERROR_EXPECT entry ${i} has unknown key(s): ${unknown.join(", ")}`)
    }
    if (
      typeof test !== "string" ||
      test.trim() === "" ||
      typeof endpoint !== "string" ||
      endpoint
        .replace(/^https?:/i, "")
        .replace(/[/*]/g, "")
        .trim() === "" ||
      /[?#]/.test(endpoint) ||
      typeof status !== "number" ||
      !Number.isInteger(status) ||
      status < 400 ||
      status > 599 ||
      (query !== undefined && !isQueryRule(query))
    ) {
      throw new Error(
        `PATROL_WEB_ERROR_EXPECT entry ${i} needs a non-empty "test", an "endpoint" without "?" or "#" ` +
          `and one 4xx/5xx "status" code; "query", when given, maps parameter names to values`,
      )
    }
    return { test, endpoint, status, ...(query === undefined ? {} : { query }) }
  })
}

function matchesTest(expected: ExpectedWebError, { title, tags }: TestIdentity): boolean {
  const wanted = expected.test.toLowerCase()
  // Playwright also makes each "@tag" written in the title a tag of the test.
  tags = [...tags, ...(title.match(/@\S+/g) ?? [])]
  if (tags.some(tag => [wanted, `@${wanted}`].includes(tag.toLowerCase()))) return true
  return !wanted.startsWith("@") && title.toLowerCase().includes(wanted)
}

/** Whole-string match in which "*" stands for any run of characters. */
function matchesPattern(value: string, pattern: string): boolean {
  const [head, ...rest] = pattern.split("*")
  if (rest.length === 0) return value === head
  const tail = rest.pop() as string
  if (!value.startsWith(head)) return false
  let from = head.length
  for (const part of rest) {
    const at = value.indexOf(part, from)
    if (at === -1) return false
    from = at + part.length
  }
  return value.length - tail.length >= from && value.endsWith(tail)
}

function matchesEndpoint(url: string, endpoint: string): boolean {
  const { origin, pathname } = new URL(url)
  const target = `${origin}${pathname}`.toLowerCase().replace(/\/+$/, "")
  const wanted = endpoint.toLowerCase().replace(/\/+$/, "")
  // Segment by segment, so that a "*" never reaches past a "/".
  const endsWith = (segments: string[]) => {
    const parts = target.split("/")
    const offset = parts.length - segments.length
    return offset >= 0 && segments.every((segment, i) => matchesPattern(parts[offset + i], segment))
  }
  return endsWith(wanted.split("/")) || endsWith(wanted.replace(/^\/+/, "").split("/"))
}

function matchesQuery(url: string, query: Record<string, string> = {}): boolean {
  const params = new URL(url).searchParams
  return Object.entries(query).every(([name, pattern]) => {
    const values = params.getAll(name)
    return values.length === 1 && matchesPattern(values[0], pattern)
  })
}

/**
 * Throws when an entry names more than one of the discovered [tests]: an
 * expectation is for one test, and a `test` value that several share would
 * silently allow the error in all of them. An entry that names none is fine,
 * since a tag filter may have left its test out of this run.
 */
export function assertOneTestPerExpectation(
  expected: ExpectedWebError[],
  tests: readonly { name: string; tags?: readonly string[] }[],
): void {
  for (const entry of expected) {
    const named = tests.filter(t => matchesTest(entry, { title: t.name, tags: t.tags ?? [] }))
    if (named.length > 1) {
      throw new Error(
        `PATROL_WEB_ERROR_EXPECT "test": ${JSON.stringify(entry.test)} matches ${named.length} tests ` +
          `(${named.map(t => t.name).join(", ")}). Use a tag or a part of the title that only one test has.`,
      )
    }
  }
}

/**
 * The entries of PATROL_WEB_ERROR_EXPECT, refused when one of them names more
 * than one of the discovered [tests].
 */
export function loadExpectedErrors(
  raw: string | undefined,
  tests: readonly { name: string; tags?: readonly string[] }[],
): ExpectedWebError[] {
  const expected = parseExpectedErrors(raw)
  assertOneTestPerExpectation(expected, tests)
  return expected
}

/**
 * The annotation a test gets for each PATROL_WEB_ERROR_EXPECT entry that
 * allowed a response in it, with the entry's index. errorExpectReporter.ts
 * reads them to name the entries nothing in the run matched.
 */
export const EXPECTED_ERROR_USED = "_patrol-error-expect-used"

/** [assertNoViolations] on what [expected] does not allow for [test]. */
export function assertNoUnexpectedViolations(
  violations: ErrorViolation[],
  expected: ExpectedWebError[],
  test: TestIdentity & { annotations?: { type: string; description?: string }[] },
): void {
  const used = new Set<ExpectedWebError>()
  const unexpected = removeExpected(violations, expected, test, used)
  for (const entry of used) {
    test.annotations?.push({ type: EXPECTED_ERROR_USED, description: String(expected.indexOf(entry)) })
  }
  assertNoViolations(unexpected)
}

const CONSOLE_MIRROR = /^Failed to load resource: the server responded with a status of (\d{3})\b/

/**
 * Removes the violations [expected] allows for [test]. Each matching response
 * consumes one console mirror with the same URL and status. A mirror of any
 * other URL, a mirror with no consumed response, and every other violation,
 * is kept. The entries that consumed a response are added to [used].
 */
export function removeExpected(
  violations: ErrorViolation[],
  expected: ExpectedWebError[],
  test: TestIdentity,
  used?: Set<ExpectedWebError>,
): ErrorViolation[] {
  const rules = expected.filter(e => matchesTest(e, test))
  if (rules.length === 0) return violations
  const consumed = new Set<ErrorViolation>()
  for (const response of violations) {
    const { kind, url, status } = response
    if (kind !== "response" || !url) continue
    const matching = rules.filter(
      r => r.status === status && matchesEndpoint(url, r.endpoint) && matchesQuery(url, r.query),
    )
    if (matching.length === 0) continue
    matching.forEach(r => used?.add(r))
    consumed.add(response)
    // The mirror may arrive on either side of its response.
    const mirror = violations.find(
      v =>
        !consumed.has(v) &&
        v.kind.startsWith("console") &&
        v.url === url &&
        Number(CONSOLE_MIRROR.exec(v.detail)?.[1]) === status,
    )
    if (mirror) consumed.add(mirror)
  }
  return violations.filter(v => !consumed.has(v))
}
