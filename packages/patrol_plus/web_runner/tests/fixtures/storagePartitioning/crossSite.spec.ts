// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import { expect, test } from "@playwright/test"
import { reachedFromFrame, startCrossSiteServer } from "./crossSite"

// Run by storagePartitioning.browser.test.ts with the runner's own config, to
// check the browser a test worker launches.
test.skip(process.env.PATROL_WEB_STORAGE_PARTITIONING !== "true", "needs storage partitioning turned on")

test("a cross-site frame reaches nothing in a test worker's browser", async ({ browser }) => {
  const server = await startCrossSiteServer()
  try {
    expect(await reachedFromFrame(browser, server.port, "127.0.0.1")).toEqual({
      broadcastChannel: false,
      localStorage: false,
    })
  } finally {
    server.close()
  }
})
