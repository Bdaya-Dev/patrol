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
 * Chromium reads one `--disable-features` switch, so Playwright's is removed
 * and replaced by a single one holding its features and the caller's, without
 * `ThirdPartyStoragePartitioning`.
 *
 * `defaultArgs` are the arguments the installed Playwright launches Chromium
 * with, so the list follows Playwright upgrades.
 */
export function partitionedLaunchOptions(defaultArgs: string[], launchOptions: LaunchOptions): LaunchOptions {
  const { args = [], ignoreDefaultArgs } = launchOptions
  // `true` drops every default, including Playwright's switch.
  const ignoresAll = ignoreDefaultArgs === true
  const replaced = ignoresAll ? [] : defaultArgs.filter(isDisableFeatures)

  const features = [...replaced, ...args.filter(isDisableFeatures)]
    .flatMap(arg => arg.slice(DISABLE_FEATURES.length).split(","))
    .filter(feature => feature !== "" && feature !== PARTITIONING)

  const otherArgs = args.filter(arg => !isDisableFeatures(arg))
  const ignored = Array.isArray(ignoreDefaultArgs) ? ignoreDefaultArgs : []

  return {
    ...launchOptions,
    args: features.length ? [...otherArgs, DISABLE_FEATURES + [...new Set(features)].join(",")] : otherArgs,
    ignoreDefaultArgs: ignoresAll ? true : [...ignored, ...replaced],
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
    process.env.PATROL_WEB_BROWSER_ARGS = JSON.stringify(partitioned.args)
    process.env.PATROL_WEB_IGNORE_DEFAULT_ARGS = JSON.stringify(partitioned.ignoreDefaultArgs)
  }
}
