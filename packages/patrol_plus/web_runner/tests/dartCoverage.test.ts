import assert from "node:assert/strict"
import * as fs from "node:fs"
import { createRequire } from "node:module"
import * as os from "node:os"
import * as path from "node:path"
import { test } from "node:test"
import { pathToFileURL } from "node:url"
import { createDartCoverage } from "./dartCoverage.ts"
import { resolveSourceMaps } from "./sourceMapResolver.ts"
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
    await resolveSourceMaps(entries, app, async url => maps.get(url) ?? null)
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
