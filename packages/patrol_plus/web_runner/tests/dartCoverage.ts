import * as fs from "fs"
import * as path from "path"
import { pathToFileURL } from "url"
import { isInside, loadPackages } from "./sourceMapResolver.ts"

/**
 * Turns V8 coverage of compiled scripts into a report of Dart sources: the
 * `lib/` files of the app and of the packages in its repository.
 */

/** [file] as an LCOV `SF:` value: relative to the project root, with `/`. */
export function lcovSourcePath(projectRoot: string, file: string): string {
  return path.relative(projectRoot, file).split(path.sep).join("/")
}

function commonDir(dirs: string[]): string {
  return dirs.reduce((common, dir) => {
    while (!isInside(dir, common) && path.dirname(common) !== common) common = path.dirname(common)
    return common
  })
}

export function createDartCoverage(projectRoot: string) {
  const libDirs = [...loadPackages(projectRoot).values()].filter(p => p.local).map(p => p.libDir)
  // Monocart drops `..` from a source path, so it gets paths relative to a
  // directory above every source; [relativizeLcov] rewrites them afterwards.
  const baseDir = commonDir([path.resolve(projectRoot), ...libDirs])
  let found = false

  return {
    baseDir,

    /**
     * Monocart's `sourceFilter`. It keeps no state, as each worker has its own
     * and they share one report cache.
     */
    sourceFilter: (sourcePath: string): boolean => sourcePath.endsWith(".dart"),

    /** Whether any entry so far carried a Dart source of the project. */
    hasSources: (): boolean => found,

    /**
     * The entries, after `resolveSourceMaps`, that carry at least one Dart
     * source of the project. The rest (SDK, dependencies, scripts without a
     * source map) would be reported as JavaScript.
     */
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    dartEntries(entries: any[]): any[] {
      return entries.filter(entry => {
        const files: (string | null)[] = entry.resolvedSources ?? []
        const own = files.map(f => !!f && f.endsWith(".dart") && libDirs.some(dir => isInside(f, dir)))
        if (!own.includes(true)) return false
        found = true
        entry.sourceMap.sourceRoot = ""
        entry.sourceMap.sources = files.map((file, i) => {
          if (!own[i]) return `excluded:///${i}`
          return pathToFileURL(file as string).href
        })
        return true
      })
    },

    /**
     * Makes the `SF:` paths of Monocart's report absolute, which is what
     * `appendZeroFillLcov` compares.
     */
    absolutizeLcov(lcovPath: string): void {
      rewriteSources(lcovPath, file => path.resolve(baseDir, file))
    },

    /** Makes the `SF:` paths of the finished report relative to the project root. */
    relativizeLcov(lcovPath: string): void {
      rewriteSources(lcovPath, file => lcovSourcePath(projectRoot, path.resolve(file)))
    },
  }
}

function rewriteSources(lcovPath: string, rewrite: (file: string) => string): void {
  if (!fs.existsSync(lcovPath)) return
  const text = fs.readFileSync(lcovPath, "utf8")
  fs.writeFileSync(
    lcovPath,
    text.replace(/^SF:(.*?)\r?$/gm, (_, file) => `SF:${rewrite(file)}`),
  )
}
