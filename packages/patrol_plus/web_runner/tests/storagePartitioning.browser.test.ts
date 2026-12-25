// Added by Bdaya-Dev — not present in the original LeanCode Patrol source. See NOTICE.md.
import assert from "node:assert/strict"
import { createServer } from "node:http"
import type { AddressInfo } from "node:net"
import { after, before, test } from "node:test"
import { chromium, type LaunchOptions } from "playwright"
import { enableStoragePartitioning, partitionedLaunchOptions } from "./storagePartitioning.ts"

const html = (body: string) => `<!doctype html><html><body>${body}</body></html>`

// `localhost` and `127.0.0.1` are different sites, so a `localhost` frame under
// a `127.0.0.1` page is third-party content.
const server = createServer((req, res) => {
  const url = new URL(req.url ?? "/", "http://localhost")
  res.setHeader("content-type", "text/html")
  if (url.pathname === "/app") {
    res.end(html("<script>window.got = []; new BroadcastChannel('c').onmessage = e => got.push(e.data)</script>"))
  } else if (url.pathname === "/frame") {
    res.end(html("<script>new BroadcastChannel('c').postMessage('frame'); localStorage.setItem('k', 'frame')</script>"))
  } else {
    res.end(html(`<iframe src="${url.searchParams.get("frame")}"></iframe>`))
  }
})
let port: number

before(async () => {
  await new Promise<void>(resolve => server.listen(0, resolve))
  port = (server.address() as AddressInfo).port
})
after(() => void server.close())

/** What a first-party `localhost` tab receives from a frame of its own origin under a page on `topHost`. */
async function reachedFromFrame(launchOptions: LaunchOptions, topHost: string) {
  const browser = await chromium.launch(launchOptions)
  try {
    const context = await browser.newContext()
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
    await browser.close()
  }
}

/** The launch options the runner ends up with after global setup turns the option on. */
async function partitioned(launchOptions: LaunchOptions): Promise<LaunchOptions> {
  const config = { projects: [{ use: { launchOptions } }] }
  const env = { ...process.env }
  process.env.PATROL_WEB_STORAGE_PARTITIONING = "true"
  try {
    await enableStoragePartitioning(config as never)
  } finally {
    process.env = env
  }
  return config.projects[0].use.launchOptions
}

test("by default Playwright lets a cross-site frame reach the first-party tab", async () => {
  assert.deepEqual(await reachedFromFrame({}, "127.0.0.1"), { broadcastChannel: true, localStorage: true })
})

test("with storage partitioning a cross-site frame reaches nothing", async () => {
  assert.deepEqual(await reachedFromFrame(await partitioned({}), "127.0.0.1"), {
    broadcastChannel: false,
    localStorage: false,
  })
})

test("with storage partitioning a same-site frame still reaches the tab", async () => {
  assert.deepEqual(await reachedFromFrame(await partitioned({}), "localhost"), {
    broadcastChannel: true,
    localStorage: true,
  })
})

test("a caller's own --disable-features is kept, in the one switch Chromium reads", () => {
  const result = partitionedLaunchOptions(["--disable-features=A,ThirdPartyStoragePartitioning,B"], {
    args: ["--disable-features=C", "--mute-audio"],
    ignoreDefaultArgs: ["--enable-automation"],
  })

  assert.deepEqual(result.args, ["--mute-audio", "--disable-features=A,B,C"])
  assert.deepEqual(result.ignoreDefaultArgs, [
    "--enable-automation",
    "--disable-features=A,ThirdPartyStoragePartitioning,B",
  ])
})

test("with every default ignored, only the caller's features stay disabled", () => {
  const result = partitionedLaunchOptions(["--disable-features=A,ThirdPartyStoragePartitioning"], {
    args: ["--disable-features=C,ThirdPartyStoragePartitioning"],
    ignoreDefaultArgs: true,
  })

  assert.deepEqual(result.args, ["--disable-features=C"])
  assert.equal(result.ignoreDefaultArgs, true)
})
