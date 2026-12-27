// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import { createServer } from "node:http"
import type { AddressInfo } from "node:net"
import type { Browser } from "playwright"

const html = (body: string) => `<!doctype html><html><body>${body}</body></html>`

/** Serves a first-party `/app` page, and a `/top` page holding a `localhost` frame that writes to it. */
export async function startCrossSiteServer(): Promise<{ port: number; close: () => void }> {
  const server = createServer((req, res) => {
    const url = new URL(req.url ?? "/", "http://localhost")
    res.setHeader("content-type", "text/html")
    if (url.pathname === "/app") {
      res.end(html("<script>window.got = []; new BroadcastChannel('c').onmessage = e => got.push(e.data)</script>"))
    } else if (url.pathname === "/frame") {
      res.end(
        html("<script>new BroadcastChannel('c').postMessage('frame'); localStorage.setItem('k', 'frame')</script>"),
      )
    } else {
      res.end(html(`<iframe src="${url.searchParams.get("frame")}"></iframe>`))
    }
  })
  await new Promise<void>(resolve => server.listen(0, resolve))
  return { port: (server.address() as AddressInfo).port, close: () => void server.close() }
}

/**
 * What a first-party `localhost` tab receives from a frame of its own origin
 * under a page on `topHost`. `localhost` and `127.0.0.1` are different sites,
 * so under `127.0.0.1` the frame is third-party content.
 */
export async function reachedFromFrame(browser: Browser, port: number, topHost: string) {
  const context = await browser.newContext()
  try {
    const app = await context.newPage()
    await app.goto(`http://localhost:${port}/app`)
    const top = await context.newPage()
    const frame = encodeURIComponent(`http://localhost:${port}/frame`)
    await top.goto(`http://${topHost}:${port}/top?frame=${frame}`, { waitUntil: "load" })
    await app.waitForTimeout(1000)
    return await app.evaluate(() => ({
      broadcastChannel: (window as unknown as { got: string[] }).got.length > 0,
      localStorage: localStorage.getItem("k") !== null,
    }))
  } finally {
    await context.close()
  }
}
