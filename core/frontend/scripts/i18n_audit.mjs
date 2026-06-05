#!/usr/bin/env node
/**
 * Audita páginas con strings hardcoded en español (sin t()).
 * Uso: node scripts/i18n_audit.mjs > i18n_audit_report.md
 *
 * Heurística:
 * - Busca literales JSX en español: caracteres con tilde, ñ, ratio alto líneas/t()
 * - Lista cada página con # strings sospechosos y los snippets
 * - Genera plantilla de keys a añadir a es.json
 */
import { readFileSync, readdirSync, statSync } from 'node:fs'
import { join, basename } from 'node:path'

const PAGES_DIR = './src/pages'
const SPANISH_PATTERN = /['"`]([^'"`]*[áéíóúÁÉÍÓÚñÑ¿¡][^'"`]{2,60})['"`]/g
const T_USAGE = /\bt\(/g

function walk(dir) {
  const files = []
  for (const f of readdirSync(dir)) {
    const p = join(dir, f)
    if (statSync(p).isDirectory()) files.push(...walk(p))
    else if (f.endsWith('.tsx')) files.push(p)
  }
  return files
}

const files = walk(PAGES_DIR)
const report = []

for (const f of files) {
  const src = readFileSync(f, 'utf8')
  const lines = src.split('\n').length
  const tCount = (src.match(T_USAGE) || []).length
  const matches = [...src.matchAll(SPANISH_PATTERN)].slice(0, 20)
  // Heurística de "no internacionalizada": ratio >40 lines per t() AND ≥5 spanish strings
  const ratio = tCount > 0 ? lines / tCount : Infinity
  const hardcoded = matches.length
  if (ratio > 30 && hardcoded >= 5) {
    report.push({ file: f, lines, tCount, ratio: ratio.toFixed(1), hardcoded, samples: matches.slice(0, 5).map((m) => m[1]) })
  }
}

report.sort((a, b) => b.hardcoded - a.hardcoded)

console.log('# i18n Audit Report — páginas con strings hardcoded')
console.log(`Total páginas con i18n insuficiente: ${report.length}`)
console.log()
console.log('| Página | Líneas | t() calls | Ratio | Strings ES | Muestras |')
console.log('|---|---:|---:|---:|---:|---|')
for (const r of report) {
  const samples = r.samples.map(s => `\`${s.replace(/`/g, "'").substring(0, 40)}\``).join(', ')
  console.log(`| ${basename(r.file)} | ${r.lines} | ${r.tCount} | ${r.ratio} | ${r.hardcoded} | ${samples} |`)
}

console.log()
console.log('## Plantilla keys i18n para añadir a es.json')
console.log('```json')
console.log('{')
for (const r of report) {
  const ns = basename(r.file, '.tsx').toLowerCase().replace(/(.)([A-Z])/g, '$1_$2').toLowerCase()
  console.log(`  "${ns}": {`)
  r.samples.forEach((s, i) => {
    const slug = s.replace(/[^a-zA-Z0-9 ]/g, '').trim().split(/\s+/).slice(0, 4).join('_').toLowerCase()
    console.log(`    "${slug || `key_${i}`}": "${s.replace(/"/g, '\\"')}"${i < r.samples.length - 1 ? ',' : ''}`)
  })
  console.log('  },')
}
console.log('}')
console.log('```')
