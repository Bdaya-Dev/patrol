// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import { errors, type Page, type Request } from "@playwright/test"
import { logger } from "./logger.ts"

// How long to wait for the Flutter/Dart side to call back __patrol__onInitialised.
// Flutter WASM apps can take a long time to fully boot, so this is configurable
// via PATROL_WEB_INIT_TIMEOUT (milliseconds). Defaults to 120 seconds.
const initTimeout = process.env.PATROL_WEB_INIT_TIMEOUT ? parseInt(process.env.PATROL_WEB_INIT_TIMEOUT) : 120000

// How long a page gets to show DDC modules. A profile, release or WASM build
// loads none, and after this the wait for them ends.
const ddcDetectTimeout = 60000

// How long the DDC modules of a debug build get to load, unless
// --web-init-timeout asks for more.
const moduleLoadTimeout = 180000

const DDC_SCRIPT = /\/(ddc_module_loader|dart_sdk)\.js$/

// How many unfinished scripts one log entry lists.
const LOGGED_SCRIPTS = 20

export type UnfinishedScript = {
  /** Without query and fragment. */
  url: string
  /** The HTTP status, the network error, or "no answer". */
  status: number | string
  /** From the request to its end, or to now. */
  ms: number
}

export type ScriptWatch = {
  /** Whether the current document asked for the DDC loader or SDK. */
  sawDdc: () => boolean
  finished: () => number
  /** The scripts of the current document that failed or are still loading. */
  unfinished: () => UnfinishedScript[]
}

export type InitialiseLog = {
  info: (message: string, ...args: never[]) => void
  error: (fields: object, message: string) => void
}

export type InitialiseOptions = {
  /** The running test's time limit; 0 or unset when there is none. */
  testTimeout?: number
  /** Whether a page whose modules hang may be loaded again. */
  reload?: boolean
  onReload?: (description: string) => void
  moduleLoadTimeout?: number
  log?: InitialiseLog
}

/**
 * The limit for one load of the DDC modules: at most a third of the test's time,
 * so that two loads leave time for the test.
 */
export function moduleLoadLimit(testTimeout = 0): number {
  const limit = Math.max(moduleLoadTimeout, initTimeout)
  return testTimeout > 0 ? Math.min(limit, Math.floor(testTimeout / 3)) : limit
}

/** Follows the scripts [page] loads. Attach it before the page navigates. */
export function watchScripts(page: Page): ScriptWatch {
  type Script = { url: string; start: number; end?: number; status?: number; error?: string }
  const scripts = new Map<Request, Script>()
  let ddc = false

  page.on("request", request => {
    if (request.isNavigationRequest() && request.frame() === page.mainFrame()) {
      scripts.clear()
      ddc = false
      return
    }
    if (request.resourceType() !== "script") return
    const url = request.url().split(/[?#]/)[0]
    if (DDC_SCRIPT.test(url)) ddc = true
    scripts.set(request, { url, start: Date.now() })
  })
  page.on("response", response => {
    const script = scripts.get(response.request())
    if (script) script.status = response.status()
  })
  page.on("requestfinished", request => {
    const script = scripts.get(request)
    if (script) script.end = Date.now()
  })
  page.on("requestfailed", request => {
    const script = scripts.get(request)
    if (!script) return
    script.end = Date.now()
    script.error = request.failure()?.errorText ?? "failed"
  })

  const failed = (script: Script) => script.error !== undefined || (script.status ?? 0) >= 400

  return {
    sawDdc: () => ddc,
    finished: () => [...scripts.values()].filter(s => s.end !== undefined && !failed(s)).length,
    unfinished: () =>
      [...scripts.values()]
        .filter(s => s.end === undefined || failed(s))
        .map(s => ({
          url: s.url,
          // Chromium drops the body of a script answered with an error status,
          // so the status says more than the network error that follows it.
          status: s.status !== undefined && s.status >= 400 ? s.status : (s.error ?? s.status ?? "no answer"),
          ms: (s.end ?? Date.now()) - s.start,
        })),
  }
}

/**
 * Whether the page got as far as starting the app within [timeout]: DDC defines
 * $dartRunMain once every module has run, other builds go straight to Dart.
 */
async function appIsStarting(page: Page, timeout: number): Promise<boolean> {
  try {
    await page.waitForFunction(
      () => typeof window.$dartRunMain === "function" || !!window.__patrol__onInitialised,
      undefined,
      { timeout },
    )
    return true
  } catch (error) {
    if (error instanceof errors.TimeoutError) return false
    throw error
  }
}

/**
 * Waits for the DDC modules of a debug build. A load that exceeds its limit is
 * logged and tried once more. No Dart code has run at that point, so loading the
 * page again cannot hide a fault of the app.
 */
async function loadModules(page: Page, scripts: ScriptWatch, options: InitialiseOptions) {
  const log: InitialiseLog = options.log ?? logger
  const limit = options.moduleLoadTimeout ?? moduleLoadLimit(options.testTimeout)
  const detect = Math.min(ddcDetectTimeout, limit)

  for (let attempt = 1; ; attempt++) {
    log.info("Waiting for DDC module loading to complete...")
    if (await appIsStarting(page, detect)) return
    // The loader's global covers a page that loaded before it was watched.
    if (!scripts.sawDdc() && !(await page.evaluate(() => "$dartLoader" in window))) {
      log.info("No DDC modules requested (non-DDC build?) — continuing")
      return
    }
    if (limit > detect && (await appIsStarting(page, limit - detect))) return

    const unfinished = scripts.unfinished()
    const listed = unfinished.slice(0, LOGGED_SCRIPTS)
    const summary =
      `DDC modules did not load within ${limit} ms: ${scripts.finished()} script(s) loaded, ` +
      `${unfinished.length} failed or unanswered` +
      listed.map(s => `\n  ${s.url} (${s.status}, ${s.ms} ms)`).join("")
    log.error(
      {
        event: "patrol-module-load-timeout",
        attempt,
        limitMs: limit,
        finished: scripts.finished(),
        unfinished: unfinished.length,
        scripts: listed,
      },
      "DDC modules did not load in time",
    )

    if (attempt === 2 || options.reload === false) throw new Error(summary)

    options.onReload?.(summary)
    log.info("Loading the page again, once")
    await page.reload({ waitUntil: "domcontentloaded", timeout: limit })
    await page.evaluate(() => {
      window.__patrol__isInitialised = true
    })
  }
}

export async function initialise(page: Page, scripts: ScriptWatch, options: InitialiseOptions = {}) {
  const log: InitialiseLog = options.log ?? logger

  // Set the flag on the current JS context as well (belt-and-suspenders with
  // the addInitScript registered by callers before navigation).
  await page.evaluate(() => {
    window.__patrol__isInitialised = true
  })

  await loadModules(page, scripts, options)

  // In DDC debug mode (Flutter 3.41+ / Dart 3.11+, DWDS 26.x), the bootstrap
  // creates window.$dartRunMain() and waits for DWDS to call it. DWDS only
  // does this for the first browser connection; subsequent page loads (e.g. the
  // test phase after setup closes) never get the "run main" signal.
  //
  // Detect this and call $dartRunMain ourselves if DWDS hasn't.
  if (await page.evaluate(() => typeof window.$dartRunMain === "function")) {
    // Give DWDS 2s to call $dartRunMain itself (avoids double-init race)
    await page
      .waitForFunction(() => !!window.$dartMainExecuted, undefined, { timeout: 2000 })
      .catch(() => {
        // DWDS didn't call it within 2s — we need to do it manually
      })

    const dartMainAlreadyRan = await page.evaluate(() => !!window.$dartMainExecuted)
    if (!dartMainAlreadyRan) {
      log.info("DWDS did not call $dartRunMain — invoking it manually")
      await page.evaluate(() => window.$dartRunMain!())
    }
  }

  logger.info("Waiting for Flutter/Dart to set __patrol__onInitialised (timeout: %dms)...", initTimeout)

  // Log periodic progress so the user knows we are still waiting for WASM.
  const start = Date.now()
  const progressInterval = setInterval(() => {
    const elapsed = ((Date.now() - start) / 1000).toFixed(1)
    logger.info("Still waiting for Flutter app to initialise... (%ss elapsed)", elapsed)
  }, 15000)

  try {
    await page.waitForFunction(
      () => {
        if (!window.__patrol__onInitialised) return false

        window.__patrol__onInitialised()

        return true
      },
      undefined,
      { timeout: initTimeout },
    )
    const elapsed = ((Date.now() - start) / 1000).toFixed(1)
    logger.info("Flutter app initialised successfully (%ss)", elapsed)
  } finally {
    clearInterval(progressInterval)
  }
}
