#!/usr/bin/env node
import { readFileSync } from 'node:fs'
const REQUIRED_HEADERS = [
  'question_hi', 'question_en',
  'option_a_hi', 'option_a_en',
  'option_b_hi', 'option_b_en',
  'option_c_hi', 'option_c_en',
  'option_d_hi', 'option_d_en',
  'correct_option', 'explanation_hi', 'explanation_en',
  'marks', 'negative_marks', 'sort_order',
  'question_origin', 'original_exam_name', 'original_exam_year',
  'source_name', 'source_title', 'source_url', 'source_page',
]
function parseCsv(text) {
  const rows = []
  let row = []
  let cell = ''
  let quoted = false
  const input = text.replace(/^\uFEFF/, '')
  for (let i = 0; i < input.length; i++) {
    const ch = input[i]
    const next = input[i + 1]
    if (ch === '"' && quoted && next === '"') { cell += '"'; i++ }
    else if (ch === '"') quoted = !quoted
    else if (ch === ',' && !quoted) { row.push(cell.trim()); cell = '' }
    else if ((ch === '\n' || ch === '\r') && !quoted) {
      if (ch === '\r' && next === '\n') i++
      row.push(cell.trim())
      if (row.some(Boolean)) rows.push(row)
      row = []
      cell = ''
    } else cell += ch
  }
  if (quoted) throw new Error('Unclosed quoted value in CSV')
  row.push(cell.trim())
  if (row.some(Boolean)) rows.push(row)
  return rows
}
const file = process.argv[2]
if (!file) {
  console.error('Usage: node scripts/validate-question-csv.mjs <csv-file>')
  process.exit(1)
}
const rows = parseCsv(readFileSync(file, 'utf8'))
if (rows.length < 2) {
  console.error('CSV has no data rows.')
  process.exit(1)
}
const headers = rows[0].map((h) => h.toLowerCase())
const missing = REQUIRED_HEADERS.filter((h) => !headers.includes(h))
if (missing.length) {
  console.error('Missing required headers:', missing.join(', '))
  process.exit(1)
}
const idx = Object.fromEntries(headers.map((h, i) => [h, i]))
const norm = (s) => (s || '').toLowerCase().replace(/\s+/g, ' ').replace(/[^\p{L}\p{N} ]/gu, '').trim()
const seen = new Set()
const errors = []
rows.slice(1).forEach((r, i) => {
  const rowNo = i + 2
  const get = (k) => (r[idx[k]] ?? '').trim()
  if (!get('question_hi') || !get('question_en')) errors.push(`Row ${rowNo}: missing question_hi/question_en`)
  for (const opt of ['a', 'b', 'c', 'd']) {
    if (!get(`option_${opt}_hi`) || !get(`option_${opt}_en`)) errors.push(`Row ${rowNo}: missing option_${opt}_hi/en`)
  }
  if (!['A', 'B', 'C', 'D'].includes(get('correct_option').toUpperCase())) errors.push(`Row ${rowNo}: invalid correct_option`)
  const marks = Number(get('marks') || 1)
  const neg = Number(get('negative_marks') || 0)
  if (!(marks > 0) || neg < 0 || neg > marks) errors.push(`Row ${rowNo}: invalid marks/negative_marks`)
  if (!['pyq', 'practice'].includes(get('question_origin').toLowerCase())) errors.push(`Row ${rowNo}: invalid question_origin`)
  try {
    const u = new URL(get('source_url'))
    if (!['http:', 'https:'].includes(u.protocol)) throw new Error()
  } catch {
    errors.push(`Row ${rowNo}: invalid source_url`)
  }
  const key = norm(get('question_hi'))
  if (key && seen.has(key)) errors.push(`Row ${rowNo}: duplicate question_hi`)
  if (key) seen.add(key)
})
console.log(`Checked ${rows.length - 1} rows — ${errors.length} issue(s) found.`)
for (const err of errors) console.log(' -', err)
process.exit(errors.length ? 1 : 0)
