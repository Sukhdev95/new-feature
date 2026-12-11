import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import {
  Plus,
  Pencil,
  Trash2,
  RefreshCw,
  BookOpen,
  Layers,
  X,
  Check,
  Search,
  Upload,
  Download,
  FileSpreadsheet,
} from 'lucide-react'
import { supabase } from '../lib/supabase'

// Database records के Type
type Subject = {
  id: string
  name: string
  name_hi: string | null
  name_en: string | null
  description: string | null
  sort_order: number
  is_active: boolean
}

type Topic = {
  id: string
  subject_id: string
  name: string
  name_hi: string | null
  name_en: string | null
  description: string | null
  sort_order: number
  is_active: boolean
}

// Subjects और Topics स्वतंत्र bilingual catalogue हैं।
export default function SubjectsTopicsPage() {
  const [subjects, setSubjects] = useState<Subject[]>([])
  const [topics, setTopics] = useState<Topic[]>([])

  // Default में सभी Exams का Common Subject Catalogue दिखाएँ।
  const [selectedSubject, setSelectedSubject] = useState('')

  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  // Catalogue में Subject और चुने हुए Subject में Topic खोजने के लिए
  const [subjectSearch, setSubjectSearch] = useState('')
  const [topicSearch, setTopicSearch] = useState('')
  const [importingCsv, setImportingCsv] = useState(false)
  const [importSummary, setImportSummary] = useState('')
  const [csvInputKey, setCsvInputKey] = useState(0)

  // Form state
  const [showSubjectForm, setShowSubjectForm] = useState(false)
  const [showTopicForm, setShowTopicForm] = useState(false)

  const [editingSubject, setEditingSubject] = useState<string | null>(null)
  const [editingTopic, setEditingTopic] = useState<string | null>(null)
  const [pendingDeleteSubjectId, setPendingDeleteSubjectId] = useState<string | null>(null)
  const [pendingDeleteTopicId, setPendingDeleteTopicId] = useState<string | null>(null)

  const [subjectNameHi, setSubjectNameHi] = useState('')
  const [subjectNameEn, setSubjectNameEn] = useState('')
  const [subjectDescription, setSubjectDescription] = useState('')
  const [subjectOrder, setSubjectOrder] = useState('0')

  const [topicNameHi, setTopicNameHi] = useState('')
  const [topicNameEn, setTopicNameEn] = useState('')
  const [topicDescription, setTopicDescription] = useState('')
  const [topicOrder, setTopicOrder] = useState('0')

  // Subject Catalogue को बिना Exam dependency के लोड करें
  async function loadSubjects() {
    setLoading(true)
    setError('')
    const { data, error } = await supabase.from('subjects')
      .select('id, name, name_hi, name_en, description, sort_order, is_active')
      .order('sort_order', { ascending: true })
    if (error) { setError(error.message); setSubjects([]) }
    else setSubjects(data || [])
    setLoading(false)
  }

  // Selected Subject के Topics लाएँ
  async function loadTopics(subjectId: string) {
    if (!subjectId) {
      setTopics([])
      return
    }

    const { data, error } = await supabase
      .from('topics')
      .select('id, subject_id, name, name_hi, name_en, description, sort_order, is_active')
      .eq('subject_id', subjectId)
      .order('sort_order', { ascending: true })

    if (error) {
      setError(error.message)
      setTopics([])
    } else {
      setTopics(data || [])
    }
  }

  useEffect(() => {
    let active = true
    void supabase
      .from('subjects')
      .select('id, name, name_hi, name_en, description, sort_order, is_active')
      .order('sort_order', { ascending: true })
      .then(({ data, error }) => {
        if (!active) return
        if (error) {
          setError(error.message)
          setSubjects([])
        } else {
          setSubjects(data || [])
        }
        setLoading(false)
      })
    return () => { active = false }
  }, [])

  useEffect(() => {
    let active = true
    if (!selectedSubject) {
      Promise.resolve().then(() => {
        if (active) setTopics([])
      })
      return () => { active = false }
    }
    void supabase
      .from('topics')
      .select('id, subject_id, name, name_hi, name_en, description, sort_order, is_active')
      .eq('subject_id', selectedSubject)
      .order('sort_order', { ascending: true })
      .then(({ data, error }) => {
        if (!active) return
        if (error) {
          setError(error.message)
          setTopics([])
        } else {
          setTopics(data || [])
        }
      })
    return () => { active = false }
  }, [selectedSubject])

  // Subject Form खोलें
  function openSubjectForm(subject?: Subject) {
    setEditingSubject(subject?.id || null)
    setSubjectNameHi(subject?.name_hi || subject?.name || '')
    setSubjectNameEn(subject?.name_en || subject?.name || '')
    setSubjectDescription(subject?.description || '')
    setSubjectOrder(String(subject?.sort_order ?? 0))
    setShowSubjectForm(true)
  }

  // Topic Form खोलें
  function openTopicForm(topic?: Topic) {
    setEditingTopic(topic?.id || null)
    setTopicNameHi(topic?.name_hi || topic?.name || '')
    setTopicNameEn(topic?.name_en || topic?.name || '')
    setTopicDescription(topic?.description || '')
    setTopicOrder(String(topic?.sort_order ?? 0))
    setShowTopicForm(true)
  }

  // Subject Save / Update
  async function saveSubject(e: FormEvent<HTMLFormElement>) {
    e.preventDefault()

    if (!subjectNameHi.trim() || !subjectNameEn.trim()) return

    setSaving(true)
    setError('')

    const payload = {
      name: subjectNameEn.trim(),
      name_hi: subjectNameHi.trim(),
      name_en: subjectNameEn.trim(),
      description: subjectDescription.trim() || null,
      sort_order: Number(subjectOrder) || 0,
    }

    const result = editingSubject
      ? await supabase.from('subjects').update(payload).eq('id', editingSubject)
      : await supabase.from('subjects').insert(payload)

    if (result.error) {
      setError(result.error.message)
    } else {
      setShowSubjectForm(false)
      await loadSubjects()
    }

    setSaving(false)
  }

  // Topic Save / Update
  async function saveTopic(e: FormEvent<HTMLFormElement>) {
    e.preventDefault()

    if (!topicNameHi.trim() || !topicNameEn.trim() || !selectedSubject) return

    setSaving(true)
    setError('')

    const payload = {
      subject_id: selectedSubject,
      name: topicNameEn.trim(),
      name_hi: topicNameHi.trim(),
      name_en: topicNameEn.trim(),
      description: topicDescription.trim() || null,
      sort_order: Number(topicOrder) || 0,
    }

    const result = editingTopic
      ? await supabase.from('topics').update(payload).eq('id', editingTopic)
      : await supabase.from('topics').insert(payload)

    if (result.error) {
      setError(result.error.message)
    } else {
      setShowTopicForm(false)
      await loadTopics(selectedSubject)
    }

    setSaving(false)
  }


  // CSV में quoted comma/newline को सुरक्षित पढ़ने वाला छोटा parser
  function parseCsvText(text: string): string[][] {
    const rows: string[][] = []
    let row: string[] = []
    let cell = ''
    let quoted = false

    for (let i = 0; i < text.length; i += 1) {
      const char = text[i]
      if (char === '"') {
        if (quoted && text[i + 1] === '"') {
          cell += '"'
          i += 1
        } else {
          quoted = !quoted
        }
      } else if (char === ',' && !quoted) {
        row.push(cell.trim())
        cell = ''
      } else if ((char === '\n' || char === '\r') && !quoted) {
        if (char === '\r' && text[i + 1] === '\n') i += 1
        row.push(cell.trim())
        if (row.some((value) => value !== '')) rows.push(row)
        row = []
        cell = ''
      } else {
        cell += char
      }
    }

    row.push(cell.trim())
    if (row.some((value) => value !== '')) rows.push(row)
    return rows
  }

  // अनुक्रमणिका CSV से Subjects और उनके Chapters/Topics bulk में जोड़ें
  async function importSyllabusCsv(file: File) {
    setImportingCsv(true)
    setError('')
    setImportSummary('')

    try {
      const csvText = await file.text()
      const rows = parseCsvText(csvText.replace(/^\uFEFF/, ''))
      if (rows.length < 2) throw new Error('CSV खाली है या उसमें data rows नहीं हैं।')

      const headers = rows[0].map((value) => value.trim().toLowerCase())
      const required = ['subject_key', 'subject_hi', 'chapter_no', 'chapter_title_hi']
      const missing = required.filter((header) => !headers.includes(header))
      if (missing.length) throw new Error(`CSV में आवश्यक columns नहीं हैं: ${missing.join(', ')}`)

      const column = (name: string) => headers.indexOf(name)
      const normalized = (value: string) => value.trim().replace(/\s+/g, ' ').toLocaleLowerCase()
      const syllabusRows = rows.slice(1).map((row) => ({
        subjectKey: row[column('subject_key')] || '',
        subjectHi: row[column('subject_hi')] || '',
        chapterNo: Number(row[column('chapter_no')]) || 0,
        chapterTitleHi: row[column('chapter_title_hi')] || '',
      })).filter((item) => item.subjectKey && item.subjectHi && item.chapterTitleHi)

      if (!syllabusRows.length) throw new Error('CSV में कोई valid Subject/Chapter row नहीं मिली।')

      const { data: existingSubjects, error: subjectLoadError } = await supabase
        .from('subjects')
        .select('id, name, name_hi, name_en')
      if (subjectLoadError) throw subjectLoadError

      const subjectMap = new Map<string, string>()
      for (const subject of existingSubjects || []) {
        const key = normalized(subject.name_hi || subject.name || '')
        if (key) subjectMap.set(key, subject.id)
      }

      let subjectsAdded = 0
      let topicsAdded = 0
      let topicsSkipped = 0
      // चार मुख्य Rajasthan GK Subjects के English नाम निश्चित रखें।
      const subjectEnglishNames: Record<string, string> = {
        'rajasthan history': 'Rajasthan History',
        'rajasthan art & culture': 'Rajasthan Art & Culture',
        'rajasthan geography': 'Rajasthan Geography',
        'rajasthan polity': 'Rajasthan Polity',
      }
      const keyToId = new Map<string, string>()

      for (const item of syllabusRows) {
        const subjectKey = item.subjectKey.trim()
        let subjectId = keyToId.get(subjectKey)
        if (!subjectId) {
          subjectId = subjectMap.get(normalized(item.subjectHi))
          if (!subjectId) {
            const { data, error: insertSubjectError } = await supabase
              .from('subjects')
              .insert({
                name: subjectEnglishNames[subjectKey.toLocaleLowerCase()] || item.subjectKey.trim(),
                name_hi: item.subjectHi,
                name_en: subjectEnglishNames[subjectKey.toLocaleLowerCase()] || item.subjectKey.trim(),
                sort_order: 0,
              })
              .select('id')
              .single()
            if (insertSubjectError) throw insertSubjectError
            const createdSubjectId: string | undefined = data?.id
            if (typeof createdSubjectId !== 'string' || !createdSubjectId) {
              throw new Error(`Subject ID नहीं मिला: ${item.subjectHi}`)
            }
            subjectId = createdSubjectId
            subjectMap.set(normalized(item.subjectHi), createdSubjectId)
            subjectsAdded += 1
          }
          if (!subjectId) throw new Error(`Subject ID resolve नहीं हुआ: ${item.subjectHi}`)
          const englishSubjectName = subjectEnglishNames[subjectKey.toLocaleLowerCase()] || item.subjectKey.trim()
          const existingSubject = (existingSubjects || []).find(subject => subject.id === subjectId)
          if (existingSubject && (!existingSubject.name_en || !existingSubject.name_en.trim())) {
            const { error: subjectNameUpdateError } = await supabase.from('subjects')
              .update({ name: englishSubjectName, name_en: englishSubjectName })
              .eq('id', subjectId)
            if (subjectNameUpdateError) throw subjectNameUpdateError
          }
          keyToId.set(subjectKey, subjectId)
        }

        if (!subjectId) throw new Error(`Subject ID resolve नहीं हुआ: ${item.subjectHi}`)
        const { data: existingTopics, error: topicLoadError } = await supabase
          .from('topics')
          .select('id, name, name_hi')
          .eq('subject_id', subjectId)
        if (topicLoadError) throw topicLoadError

        const topicExists = (existingTopics || []).some((topic) =>
          normalized(topic.name_hi || topic.name || '') === normalized(item.chapterTitleHi)
        )
        if (topicExists) {
          topicsSkipped += 1
          continue
        }

        const { error: insertTopicError } = await supabase.from('topics').insert({
          subject_id: subjectId,
          name: item.chapterTitleHi,
          name_hi: item.chapterTitleHi,
          name_en: null,
          sort_order: item.chapterNo,
        })
        if (insertTopicError) throw insertTopicError
        topicsAdded += 1
      }

      await loadSubjects()
      setImportSummary(`Import पूरा: ${subjectsAdded} नए Subjects, ${topicsAdded} नए Chapters/Topics जोड़े गए, ${topicsSkipped} पहले से मौजूद होने के कारण छोड़े गए।`)
      setSelectedSubject(keyToId.values().next().value || '')
    } catch (err) {
      setError(err instanceof Error ? err.message : 'CSV Import असफल रहा।')
    } finally {
      setImportingCsv(false)
      setCsvInputKey((value) => value + 1)
    }
  }

  // Subject Active / Inactive
  async function toggleSubject(subject: Subject) {
    const { error } = await supabase
      .from('subjects')
      .update({ is_active: !subject.is_active })
      .eq('id', subject.id)

    if (error) setError(error.message)
    else await loadSubjects()
  }

  // Topic Active / Inactive
  async function toggleTopic(topic: Topic) {
    const { error } = await supabase
      .from('topics')
      .update({ is_active: !topic.is_active })
      .eq('id', topic.id)

    if (error) setError(error.message)
    else await loadTopics(selectedSubject)
  }

  // Subject Delete (inline confirmation ke baad)
  async function deleteSubject(subject: Subject) {
    const { error } = await supabase
      .from('subjects')
      .delete()
      .eq('id', subject.id)

    setPendingDeleteSubjectId(null)
    if (error) {
      setError(error.message)
    } else {
      if (selectedSubject === subject.id) setSelectedSubject('')
      await loadSubjects()
    }
  }

  // Topic Delete (inline confirmation ke baad)
  async function deleteTopic(topic: Topic) {
    const { error } = await supabase
      .from('topics')
      .delete()
      .eq('id', topic.id)

    setPendingDeleteTopicId(null)
    if (error) setError(error.message)
    else await loadTopics(selectedSubject)
  }

  const selectedSubjectName =
    subjects.find((item) => item.id === selectedSubject)?.name || ''

  // हर Subject अपना अलग record है; नाम समान होने पर भी merge नहीं होगा।
  const subjectGroups = subjects.map((subject) => [subject])

  // Search के अनुसार Subject catalogue को filter करें।
  const filteredSubjectGroups = subjectGroups.filter((group) => {
    const query = subjectSearch.trim().toLowerCase()
    if (!query) return true
    return group.some((subject) => {
      return (subject.name_hi || subject.name).toLowerCase().includes(query) || (subject.name_en || subject.name).toLowerCase().includes(query) || (subject.description || '').toLowerCase().includes(query)
    })
  })

  // Selected Subject के Topics में नाम/विवरण से खोजें।
  const filteredTopics = topics.filter((topic) => {
    const query = topicSearch.trim().toLowerCase()
    return !query || (topic.name_hi || topic.name).toLowerCase().includes(query) || (topic.name_en || topic.name).toLowerCase().includes(query)
      || (topic.description || '').toLowerCase().includes(query)
  })

  const activeSubjects = subjects.filter((subject) => subject.is_active).length
  const activeTopics = topics.filter((topic) => topic.is_active).length

  function escapeCsvCell(value: unknown) {
    const str = String(value ?? '')
    return /[",\n\r]/.test(str) ? `"${str.replace(/"/g, '""')}"` : str
  }

  function downloadCsvFile(filename: string, rows: unknown[][]) {
    const csv = '\uFEFF' + rows.map((row) => row.map(escapeCsvCell).join(',')).join('\n')
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' })
    const url = URL.createObjectURL(blob)
    const link = document.createElement('a')
    link.href = url
    link.download = filename
    link.click()
    URL.revokeObjectURL(url)
  }

  function downloadSampleSyllabusCsv() {
    downloadCsvFile('testkosh-syllabus-sample.csv', [
      ['subject_key', 'subject_hi', 'chapter_no', 'chapter_title_hi'],
      ['Rajasthan History', 'राजस्थान का इतिहास', 1, 'राजस्थान के इतिहास के प्रमुख स्रोत'],
      ['Rajasthan History', 'राजस्थान का इतिहास', 2, 'राजस्थान की प्राचीन सभ्यताएँ'],
      ['Rajasthan Geography', 'राजस्थान का भूगोल', 1, 'राजस्थान की स्थिति, विस्तार एवं भौतिक प्रदेश'],
    ])
  }

  function exportCatalogueCsv() {
    const rows: unknown[][] = [
      ['Type', 'Subject (Hindi)', 'Subject (English)', 'Topic (Hindi)', 'Topic (English)', 'Order', 'Status'],
    ]
    if (selectedSubject && topics.length > 0) {
      const parent = subjects.find((item) => item.id === selectedSubject)
      for (const topic of filteredTopics) {
        rows.push([
          'Topic',
          parent?.name_hi || parent?.name || '',
          parent?.name_en || parent?.name || '',
          topic.name_hi || topic.name,
          topic.name_en || topic.name,
          topic.sort_order,
          topic.is_active ? 'Active' : 'Inactive',
        ])
      }
      downloadCsvFile(`testkosh-topics-${new Date().toISOString().slice(0, 10)}.csv`, rows)
      return
    }
    for (const group of filteredSubjectGroups) {
      const subject = group[0]
      rows.push([
        'Subject',
        subject.name_hi || subject.name,
        subject.name_en || subject.name,
        '',
        '',
        subject.sort_order,
        subject.is_active ? 'Active' : 'Inactive',
      ])
    }
    downloadCsvFile(`testkosh-subjects-${new Date().toISOString().slice(0, 10)}.csv`, rows)
  }

  return (
    <div className="management-page step23-management-page">
      <section className="step23-hero">
        <div className="step23-hero-copy">
          <span className="step23-eyebrow">TESTKOSH CONTENT DIRECTORY</span>
          <h1>Subjects & Topics</h1>
          <p>Student App में सीधे दिखने वाले Common Subjects और उनके Topics को Manage करें।</p>
          <div className="step23-hero-meta">
            <span><i /> Subject Catalogue Active</span>
            <span>{subjects.length} Subject Records</span>
          </div>
        </div>
        <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap' }}>
          <button
            type="button"
            className="step23-refresh-btn"
            onClick={exportCatalogueCsv}
            disabled={loading || subjects.length === 0}
            title={selectedSubject && topics.length > 0 ? 'Export selected subject topics CSV' : 'Export subjects CSV'}
          >
            <Download size={16} />
            {selectedSubject && topics.length > 0 ? 'Export Topics CSV' : 'Export Subjects CSV'}
          </button>
          <button
            className="step23-refresh-btn"
            onClick={() => {
              void loadSubjects()
              loadTopics(selectedSubject)
            }}
            disabled={loading}
          >
            <RefreshCw size={16} className={loading ? 'step23-spin' : ''} />
            {loading ? 'Refreshing...' : 'Refresh Data'}
          </button>
        </div>
      </section>


      <section className="management-card" style={{ marginBottom: 18 }}>
        <div className="management-card-heading">
          <div>
            <h2><FileSpreadsheet size={19} /> Bulk Syllabus Import</h2>
            <span>एक CSV से Subject और उसके Chapters/Topics जोड़ें</span>
          </div>
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
            <button
              type="button"
              className="secondary-btn"
              onClick={downloadSampleSyllabusCsv}
            >
              <Download size={15} /> Sample CSV
            </button>
            <label className="primary-btn" style={{ cursor: importingCsv ? 'wait' : 'pointer', opacity: importingCsv ? 0.65 : 1 }}>
              <Upload size={16} /> {importingCsv ? 'Importing...' : 'Upload Syllabus CSV'}
              <input
                key={csvInputKey}
                type="file"
                accept=".csv,text/csv"
                disabled={importingCsv}
                style={{ display: 'none' }}
                onChange={(event) => {
                  const file = event.target.files?.[0]
                  if (file) void importSyllabusCsv(file)
                }}
              />
            </label>
          </div>
        </div>
        <p className="empty-state">CSV में ये columns होने चाहिए: subject_key, subject_hi, chapter_no, chapter_title_hi. Existing Subject/Topic नाम मिलते हैं तो duplicate नहीं बनेंगे।</p>
        {importSummary && <div className="management-success">{importSummary}</div>}
      </section>

      <div className="step23-stats-grid">
        <article className="step23-stat-card"><span>Unique Subjects</span><strong>{subjectGroups.length}</strong><small>Common subject catalogue</small></article>
        <article className="step23-stat-card"><span>Active Subject Records</span><strong>{activeSubjects}</strong><small>Existing database mappings</small></article>
        <article className="step23-stat-card"><span>Selected Subject Topics</span><strong>{topics.length}</strong><small>{activeTopics} active topics</small></article>
        <article className="step23-stat-card"><span>Visible Subjects</span><strong>{filteredSubjectGroups.length}</strong><small>Based on current search</small></article>
      </div>

      {error && (
        <div className="management-error">
          {error}
          <button onClick={() => setError('')}><X size={16} /></button>
        </div>
      )}

      <div className="subject-topic-grid step23-content-grid">
        {/* Subjects Section */}
        <section className="management-card step23-panel">
          <div className="management-card-heading step23-panel-heading">
            <div>
              <h2><BookOpen size={19} /> Subjects</h2>
              <span>{subjectGroups.length} Unique Subjects · {subjects.length} Linked Records</span>
            </div>

            <div className="management-item-actions">
              <button
                className="primary-btn"
                onClick={() => openSubjectForm()}
              >
                <Plus size={16} /> Add Subject
              </button>
            </div>
          </div>

          {showSubjectForm && (
            <form className="management-form" onSubmit={saveSubject}>
              <h3>{editingSubject ? 'Edit Subject' : 'Add New Subject'}</h3>

              <input value={subjectNameHi} onChange={(e) => setSubjectNameHi(e.target.value)} placeholder="Subject Name (Hindi)" required />
              <input value={subjectNameEn} onChange={(e) => setSubjectNameEn(e.target.value)} placeholder="Subject Name (English)" required />

              <textarea
                value={subjectDescription}
                onChange={(e) => setSubjectDescription(e.target.value)}
                placeholder="Description (Optional)"
                rows={2}
              />

              <input
                type="number"
                min="0"
                value={subjectOrder}
                onChange={(e) => setSubjectOrder(e.target.value)}
                placeholder="Sort Order"
              />

              <div className="form-actions">
                <button type="button" className="secondary-btn" onClick={() => setShowSubjectForm(false)}>
                  Cancel
                </button>
                <button type="submit" className="primary-btn" disabled={saving}>
                  <Check size={16} /> {saving ? 'Saving...' : 'Save Subject'}
                </button>
              </div>
            </form>
          )}

          <div className="step23-search-wrap">
            <Search size={16} />
            <input value={subjectSearch} onChange={(e) => setSubjectSearch(e.target.value)} placeholder="Search subject or description..." />
            {subjectSearch && <button type="button" onClick={() => setSubjectSearch('')} aria-label="Clear subject search"><X size={15} /></button>}
          </div>

          {loading ? (
            <p className="empty-state">Loading Subjects...</p>
          ) : filteredSubjectGroups.length === 0 ? (
            <div className="step23-empty-state"><BookOpen size={25} /><strong>{subjects.length ? 'No matching subjects' : 'No subjects found'}</strong><span>{subjects.length ? 'Search बदलें या Clear करें।' : 'इस Catalogue Filter में अभी कोई Subject नहीं है।'}</span>{subjectSearch && <button onClick={() => setSubjectSearch('')}>Clear Search</button>}</div>
          ) : (
            <div className="subject-catalogue-list step23-subject-list">
              {filteredSubjectGroups.map((group) => (
                <article key={group[0].id} className="subject-catalogue-card">
                  <div className="subject-catalogue-heading">
                    <div>
                      <strong>{group[0].name_hi || group[0].name}</strong>
                      <small>{group[0].name_en || group[0].name}</small>
                      <small>Independent Subject</small>
                    </div>
                    <span className="subject-catalogue-count">
                      {group.filter((item) => item.is_active).length} Active
                    </span>
                  </div>

                  <div className="subject-context-list">
                    {group.map((subject) => {
                      return (
                        <div
                          key={subject.id}
                          className={`subject-context-row ${selectedSubject === subject.id ? 'selected' : ''}`}
                        >
                          <div className="subject-context-info">
                            <strong>{subject.name_hi || subject.name}</strong>
                            <small>{subject.name_en || subject.name}</small>
                            <small>{subject.is_active ? 'Active' : 'Inactive'} · Order: {subject.sort_order}</small>
                          </div>

                          <div className="subject-context-actions">
                            <button
                              className={selectedSubject === subject.id ? 'primary-btn' : 'secondary-btn'}
                              title={`इस Subject के Topics Manage करें: ${subject.name}`}
                              onClick={() => setSelectedSubject(subject.id)}
                            >
                              Manage Topics
                            </button>
                            <button title="Edit Subject" onClick={() => openSubjectForm(subject)}>
                              <Pencil size={15} />
                            </button>
                            <button
                              title={subject.is_active ? 'Deactivate' : 'Activate'}
                              onClick={() => toggleSubject(subject)}
                            >
                              {subject.is_active ? 'On' : 'Off'}
                            </button>
                            {pendingDeleteSubjectId === subject.id ? (
                              <>
                                <button
                                  type="button"
                                  title="Confirm Delete Subject"
                                  className="delete-action"
                                  onClick={() => void deleteSubject(subject)}
                                  style={{ padding: '4px 8px', fontSize: 11.5, fontWeight: 700 }}
                                >
                                  Delete?
                                </button>
                                <button
                                  type="button"
                                  title="Cancel"
                                  onClick={() => setPendingDeleteSubjectId(null)}
                                >
                                  <X size={14} />
                                </button>
                              </>
                            ) : (
                              <button
                                title="Delete Subject"
                                className="delete-action"
                                onClick={() => setPendingDeleteSubjectId(subject.id)}
                              >
                                <Trash2 size={15} />
                              </button>
                            )}
                          </div>
                        </div>
                      )
                    })}
                  </div>
                </article>
              ))}
            </div>
          )}
        </section>

        {/* Topics Section */}
        <section className="management-card step23-panel">
          <div className="management-card-heading step23-panel-heading">
            <div>
              <h2><Layers size={19} /> Topics</h2>
              <span>{topics.length} Topics</span>
            </div>

            <button
              className="primary-btn"
              onClick={() => openTopicForm()}
              disabled={!selectedSubject}
            >
              <Plus size={16} /> Add Topic
            </button>
          </div>

          {selectedSubject ? (
            <p className="selected-subject-label step23-selected-subject">
              Subject: <strong>{selectedSubjectName}</strong>
            </p>
          ) : (
            <p className="empty-state">Topics देखने के लिए पहले Subject चुनें।</p>
          )}

          {showTopicForm && selectedSubject && (
            <form className="management-form" onSubmit={saveTopic}>
              <h3>{editingTopic ? 'Edit Topic' : 'Add New Topic'}</h3>

              <input value={topicNameHi} onChange={(e) => setTopicNameHi(e.target.value)} placeholder="Topic Name (Hindi)" required />
              <input value={topicNameEn} onChange={(e) => setTopicNameEn(e.target.value)} placeholder="Topic Name (English)" required />

              <textarea
                value={topicDescription}
                onChange={(e) => setTopicDescription(e.target.value)}
                placeholder="Description (Optional)"
                rows={2}
              />

              <input
                type="number"
                min="0"
                value={topicOrder}
                onChange={(e) => setTopicOrder(e.target.value)}
                placeholder="Sort Order"
              />

              <div className="form-actions">
                <button type="button" className="secondary-btn" onClick={() => setShowTopicForm(false)}>
                  Cancel
                </button>
                <button type="submit" className="primary-btn" disabled={saving}>
                  <Check size={16} /> {saving ? 'Saving...' : 'Save Topic'}
                </button>
              </div>
            </form>
          )}

          {selectedSubject && (
            <>
              <div className="step23-search-wrap step23-topic-search">
                <Search size={16} />
                <input value={topicSearch} onChange={(e) => setTopicSearch(e.target.value)} placeholder="Search topic name or description..." />
                {topicSearch && <button type="button" onClick={() => setTopicSearch('')} aria-label="Clear topic search"><X size={15} /></button>}
              </div>
              {topics.length === 0 ? (
                <div className="step23-empty-state"><Layers size={25} /><strong>No topics added yet</strong><span>इस Subject के लिए पहला Topic जोड़ें।</span></div>
              ) : filteredTopics.length === 0 ? (
                <div className="step23-empty-state"><Search size={25} /><strong>No matching topics</strong><span>Search बदलें या Clear करें।<button onClick={() => setTopicSearch('')}>Clear Search</button></span></div>
              ) : (
              <div className="management-list step23-topic-list">
                {filteredTopics.map((topic) => (
                  <div key={topic.id} className="management-list-item">
                    <div className="management-item-main">
                      <strong>{topic.name_hi || topic.name}</strong>
                      <small>{topic.name_en || topic.name}</small>
                      <small>
                        {topic.is_active ? 'Active' : 'Inactive'} · Order: {topic.sort_order}
                      </small>
                    </div>

                    <div className="management-item-actions">
                      <button title="Edit" onClick={() => openTopicForm(topic)}>
                        <Pencil size={15} />
                      </button>
                      <button
                        title={topic.is_active ? 'Deactivate' : 'Activate'}
                        onClick={() => toggleTopic(topic)}
                      >
                        {topic.is_active ? 'On' : 'Off'}
                      </button>
                      {pendingDeleteTopicId === topic.id ? (
                        <>
                          <button
                            type="button"
                            title="Confirm Delete Topic"
                            className="delete-action"
                            onClick={() => void deleteTopic(topic)}
                            style={{ padding: '4px 8px', fontSize: 11.5, fontWeight: 700 }}
                          >
                            Delete?
                          </button>
                          <button
                            type="button"
                            title="Cancel"
                            onClick={() => setPendingDeleteTopicId(null)}
                          >
                            <X size={14} />
                          </button>
                        </>
                      ) : (
                        <button
                          title="Delete"
                          className="delete-action"
                          onClick={() => setPendingDeleteTopicId(topic.id)}
                        >
                          <Trash2 size={15} />
                        </button>
                      )}
                    </div>
                  </div>
                ))}
              </div>
              )}
            </>
          )}
        </section>
      </div>
    </div>
  )
}