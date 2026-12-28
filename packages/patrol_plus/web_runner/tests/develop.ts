// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import { chromium } from "playwright"
import { initialise, watchScripts } from "./initialise"
import { logger } from "./logger"
import { PageManager } from "./pageManager"
import { exposePatrolPlatformHandler } from "./patrolPlatformHandler"
import "./types"

process.on("SIGINT", () => {
  logger.info("\nReceived SIGINT (Ctrl+C). Shutting down gracefully...")
  process.exit(0)
})

async function develop() {
  try {
    const browser = await chromium.connectOverCDP(`http://localhost:${process.env.DEBUGGER_PORT}`)

    const context = browser.contexts().at(0) ?? (await browser.newContext())

    const page = context.pages().at(0) ?? (await context.newPage())

    const pageManager = new PageManager(context, page)
    await exposePatrolPlatformHandler(context, pageManager)

    // The page belongs to `flutter run`, so it is not loaded again from here.
    await initialise(page, watchScripts(page), { reload: false })

    setInterval(() => {}, 30000)
  } catch (error) {
    console.error("Error in develop function:", error)
  }
}

develop()
