import type { APIRequestContext } from "@playwright/test"
import * as fs from "fs"
import * as path from "path"
import { fileURLToPath } from "url"
import { logger } from "./logger.ts"

/**
 * dart2js / DDC source-map resolution (issue #28,
 * https://github.com/Bdaya-Dev/patrol/issues/28).
 *
 * Extracted out of `test.spec.ts` (same "pure, dependency-light, directly
 * testable module" pattern as `filterByTags.ts` / `resizeSettle.ts` /
 * `zeroFillLcov.ts`) so it can be unit-tested without booting the full
 * Playwright harness, and browser-tested against a REAL dart2js fixture
 * bundle (`sourceMapResolver.dart2js.browser.test.ts`).
 *
 * `buildPackageResolver`/`resolveSourceMaps` were originally written and
 * proven only against **DDC** (dartdevc) output, where the dev compiler's
 * own module system natively uses `package:<name>/<path>` source-map URIs.
 * Invora's `patrol-e2e` CI job instead runs `--profile` (dart2js), whose
 * source-map convention is different: dart2js emits three OTHER URI schemes
 * for a source, none of which are `package:`, so the original resolver's
 * `^package:` regex matched none of them and every dart2js source silently
 * lost its `sourcesContent`, producing a real `lcov.info` with 3,979 `SF:`
 * blocks and zero non-CanvasKit `LH>0` hits (see
 * invora-flutter#86 R5, `docs/patrol-coverage-r5-source-map-validation.md`,
 * for the full failure evidence including a real captured `lcov.info`).
 *
 * The three dart2js schemes, and how each is now handled:
 *
 * 1. `org-dartlang-sdk:///dart-sdk/lib/...` — Dart SDK internals. These are
 *    intentionally EXCLUDED (return `null`, same as an unresolved source):
 *    SDK source is not app coverage, and letting it through would pollute
 *    the app's zero-fill denominator and dilute per-file attribution.
 * 2. Absolute build-machine filesystem paths, e.g. (Windows)
 *    `/C:/Users/.../asn1lib-1.6.5/lib/src/asn1exception.dart` or (POSIX)
 *    `/root/.pub-cache/hosted/pub.dev/asn1lib-1.6.5/lib/src/...` — pub-cache
 *    dependency sources, emitted whenever the dependency is on a DIFFERENT
 *    filesystem drive/root than the compiled bundle. Resolved by reading
 *    the path directly, after normalizing the Windows `/X:/...`
 *    leading-slash-plus-drive-letter form dart2js emits.
 * 3. Paths relative to the compiled bundle's own output directory. This is
 *    NOT limited to first-party `lib/**` sources: when a pub-cache
 *    dependency happens to sit on the SAME filesystem drive/root as the
 *    compiled bundle, dart2js emits it as a bundle-relative path too, e.g.
 *    `../../../../../../../../Pub/Cache/hosted/pub.dev/asn1lib-1.6.5/lib/
 *    src/asn1octetstring.dart` (reproduced by forcing `PUB_CACHE` onto the
 *    checkout's own drive — see `sourceMapResolver.test.ts`) alongside the
 *    first-party shape, e.g. `../lib/features/shell/greeter.dart`.
 *
 *    Per the source-map spec, a relative `sources` entry resolves against
 *    the MAP's own location (`sourceRoot` / the directory the `.map` file
 *    itself was served from) — NOT against the project root (round-1
 *    review blocker: the original fix here unconditionally stripped every
 *    leading `../` and rejoined the remainder onto `projectRoot`, which
 *    only happens to be correct for a source that genuinely lives INSIDE
 *    `projectRoot`; for a same-drive pub-cache dependency the remainder is
 *    not `projectRoot`-relative at all, so it silently landed on a
 *    nonexistent path and resolved to `null`).
 *
 *    [resolveBundleRelativeSourceCandidates] fixes this with two
 *    complementary strategies that BOTH first-party and pub-cache-as-
 *    relative sources flow through:
 *
 *      a. [resolveBundleRelativeSourcePath] (tried first) — the original
 *         strip-all-`../`-then-rejoin-onto-`projectRoot` shortcut. This
 *         stays exactly correct for any source that lives inside
 *         `projectRoot` REGARDLESS of how deeply nested the bundle's own
 *         (real or dart2js-conceptual) output directory is: if
 *         `uri === "../".repeat(depth) + rest` — which is exactly what a
 *         relative path from `projectRoot/X` (`depth(X) === depth`) to
 *         `projectRoot/rest` looks like — stripping every leading `../`
 *         always reconstructs `rest` exactly, independent of `depth`. So
 *         first-party `lib/**` attribution keeps working unconditionally,
 *         without needing to know the bundle's true output-directory depth
 *         (which Invora's real evidence and this fork's own dart2js
 *         fixture do NOT agree on — 3 climbs vs. 1 — because dart2js's
 *         notion of the bundle's directory need not correspond to any
 *         single real, guessable filesystem depth).
 *      b. Real candidate bundle-output directories, derived from
 *         `entryUrl`/`mapUrl` (tried next, in order, when (a) doesn't
 *         resolve to a file on disk) — [uri]'s `../` climb is resolved
 *         AS-IS (no stripping) against each of `build/web`, `web`, and
 *         bare `projectRoot`, joined with the URL path segment the bundle
 *         was actually served from. This is what correctly reaches a
 *         same-drive pub-cache dependency OUTSIDE `projectRoot`: strategy
 *         (a) can't, because the remainder after stripping isn't
 *         `projectRoot`-relative, but a genuine (non-stripped) relative
 *         resolution against the REAL bundle directory is — verified
 *         empirically against a real `dart compile js -o web/main.dart.js`
 *         fixture output with `PUB_CACHE` forced onto the checkout's own
 *         drive (see `sourceMapResolver.test.ts` and
 *         `sourceMapResolver.dart2js.browser.test.ts`).
 *
 * A source that resolves to nothing on disk (any scheme) returns `null` —
 * exactly like today's "unresolved" case — rather than throwing, so a
 * partially-stale or unusual build never crashes coverage collection.
 */

/** Dart SDK internals dart2js emits under this scheme. Never app coverage. */
const SDK_SOURCE_PREFIX = "org-dartlang-sdk:"

/**
 * Matches the Windows form dart2js emits for absolute pub-cache paths: a
 * leading POSIX-style `/` immediately followed by a drive letter, e.g.
 * `/C:/Users/ahmed/AppData/Local/Pub/Cache/hosted/pub.dev/asn1lib-1.6.5/
 * lib/src/asn1exception.dart`. `fs` needs the drive-letter form
 * (`C:/Users/...`) to resolve it on Windows.
 */
const WINDOWS_DRIVE_SOURCE = /^\/([A-Za-z]:\/.+)$/

/**
 * True for `org-dartlang-sdk:` sources — Dart SDK internals, deliberately
 * excluded from app-coverage attribution (issue #28, fix item 1).
 */
export function isSdkSource(uri: string): boolean {
  return uri.startsWith(SDK_SOURCE_PREFIX)
}

/**
 * Normalizes a dart2js absolute-filesystem-path source into a path `fs` can
 * read, or `null` if [uri] isn't an absolute path at all (POSIX or the
 * Windows `/X:/...` form). Does not check the path actually exists.
 */
export function normalizeAbsoluteSourcePath(uri: string): string | null {
  const windowsMatch = uri.match(WINDOWS_DRIVE_SOURCE)
  if (windowsMatch) {
    return windowsMatch[1]
  }
  if (path.isAbsolute(uri)) {
    return uri
  }
  return null
}

/**
 * Resolves a dart2js bundle-relative source (e.g.
 * `../../../lib/features/shell/invora_app_shell.dart`, or a bare
 * `main.dart` for the entrypoint itself) against [projectRoot], by
 * discarding the leading `../` climb and joining what's left onto
 * [projectRoot]. Does not check the path actually exists.
 *
 * Exact for any source that lives INSIDE [projectRoot] (first-party
 * `lib/**`), independent of the bundle's true output-directory depth — see
 * this file's top doc comment, strategy (a), for why. NOT correct for a
 * source outside [projectRoot] (e.g. a same-drive pub-cache dependency) —
 * use [resolveBundleRelativeSourceCandidates] for the general case.
 */
export function resolveBundleRelativeSourcePath(uri: string, projectRoot: string): string {
  const stripped = uri.replace(/^(\.\.\/)+/, "")
  return path.resolve(projectRoot, stripped)
}

/**
 * Conventional on-disk locations, relative to [projectRoot], where a Dart
 * web build's compiled JS bundle (and its `.map`) can live — tried in
 * order as the base for a GENUINE (non-stripped) relative resolution of a
 * bundle-relative source, until one lands on a real file:
 *
 *   - `build/web` — `flutter build web`'s standard output directory.
 *   - `web`       — the Dart/Flutter web entrypoint directory itself;
 *                    where `dart compile js -o web/main.dart.js
 *                    web/main.dart` (this fork's own dart2js fixture, and
 *                    Invora's `WebTestBackend`'s `flutter run -d chrome`
 *                    dev-server coverage path) serves the bundle from.
 *   - "" (bare `projectRoot`) — last-resort fallback for unusual layouts.
 */
const BUNDLE_OUTPUT_SUBDIRS = ["build/web", "web", ""]

/**
 * The directory segment of [url]'s path — e.g. `/` for
 * `http://host:1234/main.dart.js`, or `/assets` for
 * `http://host:1234/assets/main.dart.js` — or `null` if [url] isn't a
 * parseable absolute URL (e.g. empty/undefined, as in a caller that hasn't
 * threaded `entryUrl`/`mapUrl` through, such as a direct unit test of
 * [buildPackageResolver]'s `package:` branch).
 */
function urlDirSegment(url: string): string | null {
  try {
    return path.dirname(new URL(url).pathname)
  } catch {
    return null
  }
}

/**
 * Ordered candidate absolute paths for a bundle-relative source-map [uri]
 * (dart2js schemes 2-as-relative and 3, issue #28 round-1 review blocker).
 * The caller should `readIfExists` each in order and use the first that
 * resolves to a real file — see this file's top doc comment for the full
 * rationale.
 *
 * [entryUrl] and [mapUrl] are the coverage entry's compiled-JS URL and its
 * resolved source-map URL respectively (`mapUrl` is preferred, since per
 * the source-map spec a relative `sources` entry resolves against the
 * map's own location; `entryUrl` is the fallback when `mapUrl` isn't a
 * parseable URL).
 */
export function resolveBundleRelativeSourceCandidates(
  uri: string,
  projectRoot: string,
  entryUrl: string,
  mapUrl: string,
): string[] {
  const candidates = [resolveBundleRelativeSourcePath(uri, projectRoot)]
  const urlDir = urlDirSegment(mapUrl) ?? urlDirSegment(entryUrl) ?? "/"
  for (const subdir of BUNDLE_OUTPUT_SUBDIRS) {
    // path.join treats a leading "/" in urlDir as just another path
    // segment (not an absolute-path reset) once combined with projectRoot
    // + subdir, so every candidate stays anchored under projectRoot.
    candidates.push(path.resolve(path.join(projectRoot, subdir, urlDir), uri))
  }
  return candidates
}

function readIfExists(filePath: string): string | null {
  try {
    if (fs.existsSync(filePath)) {
      return fs.readFileSync(filePath, "utf8")
    }
  } catch {
    // Unreadable (permissions, race with a concurrent build, etc.) — treat
    // the same as "not found": skip, don't crash coverage collection.
  }
  return null
}

export interface DartPackage {
  /** Absolute path of the package's `lib/` directory. */
  libDir: string
  /** Part of the project's own repository, not of the pub cache or the Flutter SDK. */
  local: boolean
}

/**
 * The closest `.dart_tool/package_config.json` at or above [projectRoot]. In a
 * pub workspace only the workspace root has one.
 */
export function findPackageConfig(projectRoot: string): string | null {
  let dir = path.resolve(projectRoot)
  for (;;) {
    const configPath = path.join(dir, ".dart_tool", "package_config.json")
    if (fs.existsSync(configPath)) return configPath
    const parent = path.dirname(dir)
    if (parent === dir) return null
    dir = parent
  }
}

/** True when [child] is [parent] or lies below it. */
export function isInside(child: string, parent: string): boolean {
  const relative = path.relative(parent, child)
  return relative !== ".." && !relative.startsWith(`..${path.sep}`) && !path.isAbsolute(relative)
}

/** The packages of `package_config.json`, by name. Empty without the file. */
export function loadPackages(projectRoot: string): Map<string, DartPackage> {
  const packages = new Map<string, DartPackage>()
  const configPath = findPackageConfig(projectRoot)
  if (!configPath) return packages
  const config = JSON.parse(fs.readFileSync(configPath, "utf8"))
  const absolute = (uri: string) =>
    uri.startsWith("file:") ? fileURLToPath(uri) : path.resolve(path.dirname(configPath), uri)
  const external = [config.pubCache, config.flutterRoot].filter(Boolean).map(absolute)
  for (const pkg of config.packages ?? []) {
    const root = absolute(pkg.rootUri)
    packages.set(pkg.name, {
      libDir: path.join(root, pkg.packageUri ?? "lib/"),
      local: !external.some(dir => isInside(root, dir)),
    })
  }
  return packages
}

/** The file a `flutter run` URL such as `/packages/<name>/src/a.dart` is served from. */
function servedPackageFile(uri: string, mapUrl: string, packages: Map<string, DartPackage>): string | null {
  let pathname: string
  try {
    pathname = decodeURIComponent(new URL(uri, mapUrl).pathname)
  } catch {
    return null
  }
  const match = pathname.match(/\/packages\/([^/]+)\/(.+)$/)
  const pkg = match && packages.get(match[1])
  return pkg ? path.join(pkg.libDir, match[2]) : null
}

/**
 * Maps a source-map `sources` entry to the file it names, for a Dart web build
 * rooted at [projectRoot]. Recognizes, in order:
 *
 *   1. `package:<name>/<path>` — via `package_config.json`.
 *   2. `org-dartlang-sdk:` (dart2js) — excluded, always `null`.
 *   3. Absolute filesystem paths, POSIX or Windows `/X:/...` (dart2js
 *      pub-cache dependency sources on a DIFFERENT drive/root than the
 *      bundle).
 *   4. A path relative to the map's URL that lands under
 *      `/packages/<name>/` — what DDC under `flutter run` emits
 *      (`sources: ["a.dart"]` in `/packages/<name>/a.dart.lib.js.map`).
 *   5. Everything else, treated as bundle-relative (see
 *      [resolveBundleRelativeSourceCandidates]).
 */
export function buildSourceLocator(projectRoot: string, packages = loadPackages(projectRoot)) {
  const existing = (filePath: string): string | null => (fs.existsSync(filePath) ? filePath : null)

  return (uri: string, entryUrl = "", mapUrl = ""): string | null => {
    const packageMatch = uri.match(/^package:([^/]+)\/(.+)$/)
    if (packageMatch) {
      const pkg = packages.get(packageMatch[1])
      return pkg ? existing(path.join(pkg.libDir, packageMatch[2])) : null
    }

    if (isSdkSource(uri)) {
      return null
    }

    const absolutePath = normalizeAbsoluteSourcePath(uri)
    if (absolutePath) {
      return existing(absolutePath)
    }

    const served = servedPackageFile(uri, mapUrl || entryUrl, packages)
    const candidates = resolveBundleRelativeSourceCandidates(uri, projectRoot, entryUrl, mapUrl)
    for (const candidate of served ? [served, ...candidates] : candidates) {
      if (existing(candidate) !== null) {
        return candidate
      }
    }
    return null
  }
}

/** [buildSourceLocator], returning the file's text. */
export function buildPackageResolver(projectRoot: string) {
  const locate = buildSourceLocator(projectRoot)
  return (uri: string, entryUrl = "", mapUrl = ""): string | null => {
    const file = locate(uri, entryUrl, mapUrl)
    return file === null ? null : readIfExists(file)
  }
}

/** Reads a source map; throws when it cannot. */
export type FetchSourceMap = (url: string) => Promise<string>

const fetchSourceMap: FetchSourceMap = async url => {
  const res = await fetch(url)
  if (!res.ok) throw new Error(`HTTP ${res.status}`)
  return res.text()
}

/**
 * Reads source maps the way the browser was allowed to load the app. Only the
 * app's own origin may have a certificate that does not verify (`flutter run
 * --web-tls-cert-path` with `--ignore-certificate-errors`); it is not followed
 * elsewhere by a redirect.
 */
export function sourceMapFetcher(request: APIRequestContext, appUrl: string): FetchSourceMap {
  const appOrigin = new URL(appUrl).origin
  return async url => {
    // Inline maps: nothing to request.
    if (url.startsWith("data:")) return fetchSourceMap(url)
    const own = new URL(url).origin === appOrigin
    const response = await request.get(url, own ? { ignoreHTTPSErrors: true, maxRedirects: 0 } : {})
    if (!response.ok()) throw new Error(`HTTP ${response.status()}`)
    return response.text()
  }
}

/**
 * Attaches to each entry its source map, the content of the Dart sources it
 * names, and in `resolvedSources` the file behind each of them.
 */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export async function resolveSourceMaps(entries: any[], projectRoot: string | null, fetchMap = fetchSourceMap) {
  const locate = projectRoot ? buildSourceLocator(projectRoot) : null
  let failures = 0
  let firstFailure = ""
  for (const entry of entries) {
    if (entry.source && !entry.sourceMap) {
      // The last one: a script may quote the comment earlier on, and may go on
      // after it (`//# sourceURL=`).
      const reference = [...entry.source.matchAll(/\/\/[#@][ \t]*sourceMappingURL=([^\s'"]+)/g)].pop()?.[1]
      if (reference) {
        try {
          const mapUrl = new URL(reference, entry.url).toString()
          const data = JSON.parse(await fetchMap(mapUrl))
          if (data.sources) {
            const root = data.sourceRoot ? data.sourceRoot.replace(/\/?$/, "/") : ""
            entry.resolvedSources = data.sources.map((s: string) =>
              locate ? locate(root + s, entry.url, mapUrl) : null,
            )
            data.sourcesContent ??= entry.resolvedSources.map((f: string | null) => (f && readIfExists(f)) || "")
          }
          entry.sourceMap = data
        } catch (err) {
          failures++
          firstFailure ||= `${entry.url}: ${err}`
        }
      }
    }
  }
  if (failures > 0) {
    logger.warn(`Coverage: could not read ${failures} source map(s), first: ${firstFailure}`)
  }
}
