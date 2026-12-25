// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import type { FullConfig, LaunchOptions } from "@playwright/test"
import { chromium } from "playwright"

const DISABLE_FEATURES = "--disable-features="
const PARTITIONING = "ThirdPartyStoragePartitioning"

const isDisableFeatures = (arg: string) => arg.startsWith(DISABLE_FEATURES)

/**
 * Rewrites launch options so that Chromium partitions third-party storage, as
 * a real Chrome does. Playwright turns that off with its own
 * `--disable-features` switch (microsoft/playwright#32230).
 *
 * Chromium reads the last `--disable-features` switch, and the caller's
 * arguments come after Playwright's, so one switch is appended holding
 * Playwright's features and the caller's, without
 * `ThirdPartyStoragePartitioning`.
 *
 * `defaultArgs` are the arguments the installed Playwright launches Chromium
 * with, so the list follows Playwright upgrades.
 */
export function partitionedLaunchOptions(defaultArgs: string[], launchOptions: LaunchOptions): LaunchOptions {
  const { args = [], ignoreDefaultArgs } = launchOptions
  // A default the caller ignores is not on the command line to begin with.
  const defaults = defaultArgs.filter(
    arg => ignoreDefaultArgs !== true && !(Array.isArray(ignoreDefaultArgs) && ignoreDefaultArgs.includes(arg)),
  )
  const switches = [...defaults, ...args].filter(isDisableFeatures)
  if (!switches.length) {
    return launchOptions
  }

  const features = switches
    .flatMap(arg => arg.slice(DISABLE_FEATURES.length).split(","))
    .filter(feature => feature !== "" && feature !== PARTITIONING)

  return {
    ...launchOptions,
    args: [...args.filter(arg => !isDisableFeatures(arg)), DISABLE_FEATURES + [...new Set(features)].join(",")],
  }
}

/** Starts the browser once and reads the arguments Playwright gave it. */
async function playwrightDefaultArgs({ channel, executablePath, chromiumSandbox }: LaunchOptions): Promise<string[]> {
  const server = await chromium.launchServer({ headless: true, channel, executablePath, chromiumSandbox })
  try {
    return server.process().spawnargs
  } finally {
    await server.close()
  }
}

/**
 * Called from global setup when `--web-storage-partitioning` is on. Changes the
 * options `setup.ts` launches with, and the environment the test workers read
 * their own options from.
 */
export async function enableStoragePartitioning(config: FullConfig): Promise<void> {
  if (process.env.PATROL_WEB_STORAGE_PARTITIONING !== "true") {
    return
  }

  for (const project of config.projects) {
    const { channel, launchOptions = {} } = project.use
    const defaultArgs = await playwrightDefaultArgs({ channel, ...launchOptions })
    const partitioned = partitionedLaunchOptions(defaultArgs, launchOptions)
    project.use.launchOptions = partitioned
    process.env.PATROL_WEB_BROWSER_ARGS = JSON.stringify(partitioned.args ?? [])
  }
}
