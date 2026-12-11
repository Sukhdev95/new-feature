import { execFileSync } from 'node:child_process'
import { existsSync } from 'node:fs'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const scriptDir = dirname(fileURLToPath(import.meta.url))
const appDir = resolve(scriptDir, '..')
const repoRoot = resolve(appDir, '..', '..')

function resolveBin(relativePath) {
  const candidates = [
    resolve(appDir, 'node_modules', relativePath),
    resolve(repoRoot, 'node_modules', relativePath),
  ]
  for (const candidate of candidates) {
    if (existsSync(candidate)) {
      return candidate
    }
  }
  return null
}

const tscBin = resolveBin('typescript/bin/tsc')
const viteBin = resolveBin('vite/bin/vite.js')

if (!tscBin || !viteBin) {
  console.error(
    '\n[TestKosh Admin Build] Required dependencies (typescript / vite) were not found.\n' +
      `Please run "npm install" once in the project root folder:\n  ${repoRoot}\n` +
      'Then run "npm run build" again.\n',
  )
  process.exit(1)
}

execFileSync(process.execPath, [tscBin, '-b'], { cwd: appDir, stdio: 'inherit' })
execFileSync(process.execPath, [viteBin, 'build'], { cwd: appDir, stdio: 'inherit' })
