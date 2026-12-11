// CSV Template के Headers
export const CSV_HEADERS = [
  'question_hi',
  'question_en',
  'option_a_hi',
  'option_a_en',
  'option_b_hi',
  'option_b_en',
  'option_c_hi',
  'option_c_en',
  'option_d_hi',
  'option_d_en',
  'correct_option',
  'explanation_hi',
  'explanation_en',
  'marks',
  'negative_marks',
  'sort_order',
  'question_origin',
  'original_exam_name',
  'original_exam_year',
  'source_name',
  'source_title',
  'source_url',
  'source_page',
]

// बड़े Question Bank को छोटे Batches में Query करने के लिए
export const QUERY_BATCH_SIZE = 500

// =====================================================
// CSV Template Download
// =====================================================

export function downloadTemplate() {
  const csv = [
    CSV_HEADERS.join(','),
    [
      'भारत की राजधानी क्या है?',
      'What is the capital of India?',
      'नई दिल्ली',
      'New Delhi',
      'मुंबई',
      'Mumbai',
      'जयपुर',
      'Jaipur',
      'भोपाल',
      'Bhopal',
      'A',
      'नई दिल्ली भारत की राजधानी है।',
      'New Delhi is the capital of India.',
      '1',
      '0.25',
      '1',
      'practice',
      '',
      '',
      'NCERT',
      'भारत की पाठ्यपुस्तक',
      'https://ncert.nic.in/',
      'संबंधित अध्याय / पृष्ठ संख्या',
    ].map(value => `"${value.replace(/"/g, '""')}"`).join(','),
  ].join('\r\n')

  const blob = new Blob(['\uFEFF' + csv], {
    type: 'text/csv;charset=utf-8;',
  })

  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')

  link.href = url
  link.download = 'TestKosh_Question_Import_Template.csv'
  link.click()

  URL.revokeObjectURL(url)
}

// =====================================================
// CSV Parser
// =====================================================

// Quoted values, commas और line breaks को सही तरीके से पढ़ता है
export function parseCSV(text: string): string[][] {
  const rows: string[][] = []
  let row: string[] = []
  let value = ''
  let insideQuotes = false

  const input = text.replace(/^\uFEFF/, '')

  for (let i = 0; i < input.length; i++) {
    const char = input[i]
    const next = input[i + 1]

    if (char === '"' && insideQuotes && next === '"') {
      value += '"'
      i++
    } else if (char === '"') {
      insideQuotes = !insideQuotes
    } else if (char === ',' && !insideQuotes) {
      row.push(value.trim())
      value = ''
    } else if ((char === '\n' || char === '\r') && !insideQuotes) {
      if (char === '\r' && next === '\n') i++

      row.push(value.trim())

      if (row.some(cell => cell !== '')) {
        rows.push(row)
      }

      row = []
      value = ''
    } else {
      value += char
    }
  }

  if (insideQuotes) {
    throw new Error('CSV में कोई Quoted Value ठीक से बंद नहीं हुई है।')
  }

  row.push(value.trim())

  if (row.some(cell => cell !== '')) {
    rows.push(row)
  }

  return rows
}

// Duplicate Detection के लिए Question Text Normalize करें
export function normalizeQuestion(value: string) {
  return value
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .replace(/[^\p{L}\p{N} ]/gu, '')
    .trim()
}

// HTTP / HTTPS Source URL Validate करें
export function isValidHttpUrl(value: string) {
  try {
    const url = new URL(value.trim())
    return url.protocol === 'http:' || url.protocol === 'https:'
  } catch {
    return false
  }
}

// =====================================================
// Automatic Question Quality Checker
// =====================================================

// यह Score केवल Content Completeness और Format जाँचता है।
// यह किसी तथ्य की सत्यता या Source की विश्वसनीयता प्रमाणित नहीं करता।
export function calculateQualityScore(data: {
  questionHi: string
  questionEn: string
  optionsCount: number
  hasCorrectAnswer: boolean
  hasExplanation: boolean
  sourceName: string
  sourceTitle: string
  sourceUrl: string
  marks: number
  negativeMarks: number
}) {
  let score = 0
  const issues: string[] = []

  // Question Text: 15 अंक
  if (data.questionHi.trim() || data.questionEn.trim()) {
    score += 15
  } else {
    issues.push('Question Text उपलब्ध नहीं है।')
  }

  // चारों Options: 20 अंक
  if (data.optionsCount === 4) {
    score += 20
  } else {
    issues.push(`चार Options की जगह ${data.optionsCount} Options मिले।`)
  }

  // Correct Answer: 20 अंक
  if (data.hasCorrectAnswer) {
    score += 20
  } else {
    issues.push('Correct Answer उपलब्ध या Valid नहीं है।')
  }

  // Explanation: 10 अंक
  if (data.hasExplanation) {
    score += 10
  } else {
    issues.push('Explanation उपलब्ध नहीं है।')
  }

  // Source Name और Source Title: 10 अंक
  if (data.sourceName.trim()) {
    score += 5
  } else {
    issues.push('Source Name उपलब्ध नहीं है।')
  }

  if (data.sourceTitle.trim()) {
    score += 5
  } else {
    issues.push('Source Title उपलब्ध नहीं है।')
  }

  // Source URL: 10 अंक
  if (isValidHttpUrl(data.sourceUrl)) {
    score += 10
  } else {
    issues.push('Valid HTTP/HTTPS Source URL उपलब्ध नहीं है।')
  }

  // Marks और Negative Marks: 5 अंक
  if (
    Number.isFinite(data.marks) &&
    Number.isFinite(data.negativeMarks) &&
    data.marks >= 0 &&
    data.negativeMarks >= 0
  ) {
    score += 5
  } else {
    issues.push('Marks या Negative Marks सही नहीं हैं।')
  }

  // Hindi और English दोनों: 10 अंक
  if (data.questionHi.trim() && data.questionEn.trim()) {
    score += 10
  } else if (data.questionHi.trim() || data.questionEn.trim()) {
    score += 5
    issues.push('Question का Hindi या English Version उपलब्ध नहीं है।')
  } else {
    issues.push('Hindi और English दोनों Question Text उपलब्ध नहीं हैं।')
  }

  return {
    score: Math.min(100, score),
    issues,
  }
}

// Database के अलग-अलग Tables से IDs को Batch में पढ़ें
// TSX में Generic Type को सही पहचानने के लिए <T,> syntax का उपयोग करें।
export const splitIntoBatches = <T,>(items: T[], batchSize: number): T[][] => {
  const batches: T[][] = []

  for (let i = 0; i < items.length; i += batchSize) {
    batches.push(items.slice(i, i + batchSize))
  }

  return batches
}

// =====================================================