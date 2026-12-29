import assert from "node:assert/strict"
import { execFileSync } from "node:child_process"
import * as fs from "node:fs"
import * as https from "node:https"
import { createRequire } from "node:module"
import * as os from "node:os"
import * as path from "node:path"
import { test } from "node:test"
import { pathToFileURL } from "node:url"
import { request } from "@playwright/test"
import { createDartCoverage } from "./dartCoverage.ts"
import { resolveSourceMaps, sourceMapFetcher } from "./sourceMapResolver.ts"
import { appendZeroFillLcov } from "./zeroFillLcov.ts"

const MonocartReport = createRequire(import.meta.url)("monocart-coverage-reports")

const ORIGIN = "https://app.test:8443"

function write(file: string, content: string): void {
  fs.mkdirSync(path.dirname(file), { recursive: true })
  fs.writeFileSync(file, content)
}

/**
 * A script as `flutter run` serves it: its map sits next to it and names the
 * Dart file relative to itself, without `sourcesContent`.
 */
function servedScript(urlPath: string, source: string) {
  const name = urlPath.slice(urlPath.lastIndexOf("/") + 1)
  const js = `function f() {\n  return 1;\n}\nf();\n`
  const url = `${ORIGIN}/${urlPath}.lib.js`
  return {
    entry: {
      url,
      source: `${js}//# sourceMappingURL=${name}.lib.js.map\n`,
      functions: [
        { functionName: "", isBlockCoverage: true, ranges: [{ startOffset: 0, endOffset: js.length, count: 1 }] },
      ],
    },
    // Line n of the script comes from line n of the source.
    map: [`${url}.map`, JSON.stringify({ version: 3, sources: [source], names: [], mappings: "AAAA;AACA;AACA;AACA" })],
  }
}

test("a report of a pub workspace app names the Dart sources of the app and its packages", async () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "dart-coverage-"))
  try {
    const app = path.join(root, "app")
    const cache = path.join(root, "pub-cache")
    const dart = "int f() {\n  return 1;\n}\nfinal x = f();\n"
    for (const file of [
      "app/lib/main.dart",
      "app/lib/unused.dart",
      "app/integration_test/app_test.dart",
      "packages/dep/lib/main.dart",
      "pub-cache/third_party/lib/third_party.dart",
    ]) {
      write(path.join(root, file), dart)
    }
    write(
      path.join(root, ".dart_tool", "package_config.json"),
      JSON.stringify({
        configVersion: 2,
        pubCache: pathToFileURL(cache).href,
        packages: [
          { name: "app", rootUri: "../app", packageUri: "lib/" },
          { name: "dep", rootUri: "../packages/dep", packageUri: "lib/" },
          { name: "third_party", rootUri: pathToFileURL(path.join(cache, "third_party")).href, packageUri: "lib/" },
        ],
      }),
    )

    const scripts = [
      servedScript("packages/app/main.dart", "main.dart"),
      servedScript("packages/dep/main.dart", "main.dart"),
      servedScript("packages/third_party/third_party.dart", "third_party.dart"),
      servedScript("integration_test/app_test.dart", "app_test.dart"),
      servedScript("dart_sdk", "org-dartlang-sdk:///dart-sdk/lib/core/core.dart"),
    ]
    const maps = new Map(scripts.map(s => s.map as [string, string]))
    const entries = [...scripts.map(s => s.entry), { url: `${ORIGIN}/main.dart.js`, source: "f();\n", functions: [] }]

    const coverage = createDartCoverage(app)
    await resolveSourceMaps(entries, app, async url => maps.get(url)!)
    const outputDir = path.join(app, "coverage")
    const report = new MonocartReport({
      outputDir,
      reports: ["lcovonly"],
      baseDir: coverage.baseDir,
      sourceFilter: coverage.sourceFilter,
      logging: "off",
    })
    await report.add(coverage.dartEntries(entries))
    await report.generate()
    const lcov = path.join(outputDir, "lcov.info")
    coverage.absolutizeLcov(lcov)
    appendZeroFillLcov(app, lcov, null)
    coverage.relativizeLcov(lcov)

    const text = fs.readFileSync(lcov, "utf8")
    const sources = [...text.matchAll(/^SF:(.*)$/gm)].map(m => m[1]).sort()
    assert.deepEqual(sources, ["../packages/dep/lib/main.dart", "lib/main.dart", "lib/unused.dart"])
    assert.match(text, /^DA:2,1$/m)
  } finally {
    fs.rmSync(root, { recursive: true, force: true })
  }
})

test("reads inline maps, and the map named last in a script", async () => {
  const map = JSON.stringify({ version: 3, sources: [], names: [], mappings: "" })
  const inline = `data:application/json;base64,${Buffer.from(map).toString("base64")}`
  const entries: { url: string; source: string; sourceMap?: unknown }[] = [
    { url: `${ORIGIN}/inline.js`, source: `f();\n//# sourceMappingURL=${inline}\n` },
    {
      url: `${ORIGIN}/named.js`,
      source: `"//# sourceMappingURL=quoted.map";\n//# sourceMappingURL=named.js.map\n//# sourceURL=named.js\n`,
    },
  ]
  const context = await request.newContext()
  const read = sourceMapFetcher(context, ORIGIN)
  const asked: string[] = []
  await resolveSourceMaps(entries, null, async url => {
    asked.push(url)
    return url.startsWith("data:") ? read(url) : map
  })
  await context.dispose()
  assert.deepEqual(asked, [inline, `${ORIGIN}/named.js.map`])
  assert.ok(entries.every(e => e.sourceMap))
})

test("accepts an unverified certificate from the app's origin only", async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "coverage-tls-"))
  const [key, cert] = [path.join(dir, "key.pem"), path.join(dir, "cert.pem")]
  execFileSync(
    "openssl",
    [
      "req",
      "-x509",
      "-newkey",
      "rsa:2048",
      "-nodes",
      "-days",
      "1",
      "-subj",
      "/CN=localhost",
      "-keyout",
      key,
      "-out",
      cert,
    ],
    { stdio: "ignore" },
  )
  const server = https.createServer({ key: fs.readFileSync(key), cert: fs.readFileSync(cert) }, (req, res) => {
    if (req.url === "/gone.map") res.statusCode = 404
    res.end("{}")
  })
  await new Promise<void>(resolve => server.listen(0, "127.0.0.1", resolve))
  const { port } = server.address() as { port: number }
  const context = await request.newContext()
  try {
    const read = sourceMapFetcher(context, `https://localhost:${port}`)
    assert.equal(await read(`https://localhost:${port}/a.map`), "{}")
    await assert.rejects(read(`https://127.0.0.1:${port}/a.map`), /certificate/i)
    await assert.rejects(read(`https://localhost:${port}/gone.map`), /HTTP 404/)
  } finally {
    await context.dispose()
    server.close()
    fs.rmSync(dir, { recursive: true, force: true })
  }
})
