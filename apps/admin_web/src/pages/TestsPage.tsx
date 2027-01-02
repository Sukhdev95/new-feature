import { useEffect, useMemo, useState } from 'react'
import type { CSSProperties, FormEvent } from 'react'
import {
  Search, Plus, RefreshCw, Pencil, X, Copy, BookOpen, ClipboardList,
  GraduationCap, Newspaper, CalendarDays, Clock3,
  FileQuestion, ShieldCheck, Send, AlertCircle, Layers3,
} from 'lucide-react'
import { supabase } from '../lib/supabase'
import QuestionBankAdvanced from './QuestionBankAdvanced'
import { CreateCategoryTestForm, type BankTest } from './question-bank/QuestionBankNavigation'
import type { BankCategory } from './question-bank/questionBank.types'

type TestRecord = {
  id: string
  title: string
  title_hi: string | null
  title_en: string | null
  description: string | null
  test_type: string | null
  original_exam_name: string | null
  original_exam_year: number | null
  exam_shift: string | null
  subject_id: string | null
  topic_id: string | null
  duration_minutes: number
  total_questions: number
  total_marks: number
  negative_marking: boolean
  negative_marks: number
  price: number
  is_published: boolean
  scheduled_publish_at?: string | null
  created_at?: string
}

type Readiness = {
  active: number
  approved: number
  marks: number
  ready: boolean
  issues: string[]
}

const categories: { id: BankCategory | 'all'; label: string; short: string; icon: typeof BookOpen }[] = [
  { id: 'all', label: 'All Tests', short: 'All', icon: Layers3 },
  { id: 'pyq', label: 'Previous Year Papers', short: 'PYQ', icon: BookOpen },
  { id: 'mcq', label: 'MCQ Practice', short: 'MCQ', icon: ClipboardList },
  { id: 'subject_topic', label: 'Subject Based Topic Test', short: 'Subject', icon: GraduationCap },
  { id: 'current_affairs', label: 'Current Affairs', short: 'Current Affairs', icon: Newspaper },
  { id: 'daily_quiz', label: 'Daily Quiz', short: 'Daily Quiz', icon: CalendarDays },
]

const categoryForTest = (type: string | null): BankCategory | 'other' => {
  if (type === 'pyq') return 'pyq'
  if (type === 'practice_test' || type === 'mock_test' || type === 'mixed_test') return 'mcq'
  if (type === 'topic_test') return 'subject_topic'
  if (type === 'current_affairs') return 'current_affairs'
  if (type === 'daily_quiz') return 'daily_quiz'
  return 'other'
}

const categoryLabel = (type: string | null) => {
  const key = categoryForTest(type)
  return categories.find(item => item.id === key)?.label ?? 'Unclassified Test'
}

const emptyReadiness: Readiness = { active: 0, approved: 0, marks: 0, ready: false, issues: [] }

export default function TestsPage() {
  const [tests, setTests] = useState<TestRecord[]>([])
  const [loading, setLoading] = useState(true)
  const [selectedTestId, setSelectedTestId] = useState('')
  const [activeCategory, setActiveCategory] = useState<BankCategory | 'all'>('all')
  const [publishFilter, setPublishFilter] = useState<'all' | 'published' | 'draft'>('all')
  const [yearFilter, setYearFilter] = useState<string>('all')
  const [search, setSearch] = useState('')
  const [showCreate, setShowCreate] = useState(false)
  const [showCategoryPicker, setShowCategoryPicker] = useState(false)
  const [createCategory, setCreateCategory] = useState<BankCategory>('pyq')
  const [editing, setEditing] = useState<TestRecord | null>(null)
  const [saving, setSaving] = useState(false)
  const [duplicating, setDuplicating] = useState(false)
  const [editError, setEditError] = useState('')
  const [notice, setNotice] = useState('')
  const [error, setError] = useState('')
  const [readiness, setReadiness] = useState<Readiness>(emptyReadiness)
  const [checking, setChecking] = useState(false)
  const [publishing, setPublishing] = useState(false)
  const [showPublishOptions, setShowPublishOptions] = useState(false)
  const [publishMode, setPublishMode] = useState<'now' | 'schedule'>('now')
  const [scheduledDateTime, setScheduledDateTime] = useState('')
  const [editForm, setEditForm] = useState({
    titleHi: '', titleEn: '', folder: '', year: '', shift: '',
    description: '', duration: '30', questions: '30', marks: '30',
    negativeMarking: false, negativeMarks: '0',
  })

  const loadTests = async () => {
    setLoading(true)
    const { data, error: loadError } = await supabase
      .from('tests')
      .select('*')
      .neq('test_type', 'mixed_test')
      .order('created_at', { ascending: false })
    if (loadError) {
      setError(loadError.message)
      setTests([])
    } else {
      setTests((data ?? []) as TestRecord[])
      setError('')
    }
    setLoading(false)
  }

  useEffect(() => {
    let active = true
    Promise.resolve().then(() => {
      if (active) void loadTests()
    })
    return () => { active = false }
  }, [])

  const availableYears = useMemo(() => {
    const years = new Set<number>()
    for (const test of tests) {
      if (typeof test.original_exam_year === 'number' && test.original_exam_year > 0) {
        years.add(test.original_exam_year)
      }
    }
    return [...years].sort((a, b) => b - a)
  }, [tests])

  const hasLibraryFilters =
    activeCategory !== 'all' ||
    publishFilter !== 'all' ||
    yearFilter !== 'all' ||
    search.trim().length > 0

  const visibleTests = useMemo(() => {
    const term = search.trim().toLowerCase()
    return tests.filter(test => {
      const category = categoryForTest(test.test_type)
      const matchesCategory = activeCategory === 'all' || category === activeCategory
      const matchesPublish =
        publishFilter === 'all' ||
        (publishFilter === 'published' ? test.is_published : !test.is_published)
      const matchesYear =
        yearFilter === 'all' || String(test.original_exam_year ?? '') === yearFilter
      const matchesSearch = !term || [
        test.title, test.title_hi, test.title_en, test.original_exam_name,
      ].some(value => (value ?? '').toLowerCase().includes(term))
      return matchesCategory && matchesPublish && matchesYear && matchesSearch
    })
  }, [tests, activeCategory, publishFilter, yearFilter, search])

  const selectedTest = tests.find(test => test.id === selectedTestId) ?? null
  const selectedTestCategory: BankCategory | undefined = selectedTest
    ? (() => {
        const category = categoryForTest(selectedTest.test_type)
        return category === 'other' ? undefined : category
      })()
    : undefined

  async function checkReadiness(test: TestRecord, silent = false): Promise<Readiness> {
    if (!silent) setChecking(true)
    const { data: rows, error: rowsError } = await supabase
      .from('test_questions')
      .select('question_id, marks, questions!inner(id,is_active)')
      .eq('test_id', test.id)
      .eq('questions.is_active', true)

    if (rowsError) {
      if (!silent) {
        setError(rowsError.message)
        setChecking(false)
      }
      throw rowsError
    }

    const activeRows = (rows ?? []) as Array<{ question_id: string; marks: number | null }>
    const ids = [...new Set(activeRows.map(row => row.question_id))]
    let reviews: Array<{
      question_id: string
      review_status: string
    }> = []

    if (ids.length) {
      const { data, error: reviewError } = await supabase
        .from('question_quality_reviews')
        .select('question_id, review_status')
        .in('question_id', ids)
      if (reviewError) {
        if (!silent) {
          setError(reviewError.message)
          setChecking(false)
        }
        throw reviewError
      }
      reviews = data ?? []
    }

    const approvedIds = new Set(reviews
      .filter(row => row.review_status === 'approved')
      .map(row => row.question_id))
    const active = ids.length
    const approved = approvedIds.size
    const mappedMarks = activeRows.reduce((sum, row) => sum + Number(row.marks ?? 0), 0)
    const issues: string[] = []
    if (active !== Number(test.total_questions)) issues.push(`Active Questions ${active}/${test.total_questions}`)
    if (approved !== Number(test.total_questions)) issues.push(`Approved Questions ${approved}/${test.total_questions}`)
    if (mappedMarks !== Number(test.total_marks)) issues.push(`Mapped Marks ${mappedMarks}/${test.total_marks}`)

    const result = {
      active, approved, marks: mappedMarks,
      ready: active === Number(test.total_questions) &&
        approved === Number(test.total_questions) &&
        mappedMarks === Number(test.total_marks) &&
        Number(test.total_questions) > 0,
      issues,
    }
    setReadiness(result)
    if (!silent) {
      setChecking(false)
      setError('')
    }
    return result
  }

  useEffect(() => {
    const activeTest = tests.find(test => test.id === selectedTestId) ?? null
    let active = true
    Promise.resolve().then(() => {
      if (!active) return
      if (!activeTest) {
        setReadiness(emptyReadiness)
        return
      }
      void checkReadiness(activeTest, true).catch(() => {
        if (active) setReadiness(emptyReadiness)
      })
    })
    return () => { active = false }
  }, [selectedTestId, tests])

  function startCreate(category: BankCategory) {
    setCreateCategory(category)
    setShowCreate(true)
  }

  function requestCreate() {
    if (activeCategory === 'all') {
      setShowCategoryPicker(true)
      return
    }
    startCreate(activeCategory)
  }

  async function handleCreated(created: BankTest) {
    setShowCreate(false)
    await loadTests()
    const createdCategory = categoryForTest(created.test_type)
    setActiveCategory(createdCategory === 'other' ? 'all' : createdCategory)
    setSelectedTestId(created.id)
    setNotice('Test created. Add questions in the workspace below.')
  }

  function startEdit(test: TestRecord) {
    setEditError('')
    setEditForm({
      titleHi: test.title_hi ?? '',
      titleEn: test.title_en ?? test.title,
      folder: test.original_exam_name ?? '',
      year: test.original_exam_year ? String(test.original_exam_year) : '',
      shift: test.exam_shift ?? '',
      description: test.description ?? '',
      duration: String(test.duration_minutes),
      questions: String(test.total_questions),
      marks: String(test.total_marks),
      negativeMarking: test.negative_marking,
      negativeMarks: String(test.negative_marks ?? 0),
    })
    setEditing(test)
  }

  async function saveEdit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!editing || saving) return
    setSaving(true)
    setEditError('')
    const isPyq = editing.test_type === 'pyq'
    const isCurrent = editing.test_type === 'current_affairs'
    const year = editForm.year.trim() ? Number(editForm.year) : null
    if (!editForm.titleHi.trim() || !editForm.titleEn.trim()) {
      setEditError('Hindi और English दोनों नाम भरें।')
      setSaving(false)
      return
    }
    if (Number(editForm.duration) < 1 || Number(editForm.questions) < 1 || Number(editForm.marks) < 1) {
      setEditError('Duration, Questions और Marks सही दर्ज करें।')
      setSaving(false)
      return
    }
    if (isPyq && !editForm.folder.trim()) {
      setEditError('PYQ Exam Folder Name आवश्यक है।')
      setSaving(false)
      return
    }
    if (isCurrent && !['rajasthan', 'india'].includes(editForm.folder.trim().toLowerCase())) {
      setEditError('Current Affairs Folder Rajasthan या India होना चाहिए।')
      setSaving(false)
      return
    }
    if (year !== null && (!Number.isInteger(year) || year < 1900 || year > new Date().getFullYear())) {
      setEditError('Exam Year सही दर्ज करें।')
      setSaving(false)
      return
    }

    const { error: updateError } = await supabase.from('tests').update({
      title: editForm.titleEn.trim(),
      title_hi: editForm.titleHi.trim(),
      title_en: editForm.titleEn.trim(),
      original_exam_name: (isPyq || isCurrent) ? editForm.folder.trim() : editing.original_exam_name,
      original_exam_year: isPyq ? year : editing.original_exam_year,
      exam_shift: isPyq ? (editForm.shift.trim() || null) : editing.exam_shift,
      description: editForm.description.trim() || null,
      duration_minutes: Number(editForm.duration),
      total_questions: Number(editForm.questions),
      total_marks: Number(editForm.marks),
      negative_marking: editForm.negativeMarking,
      negative_marks: editForm.negativeMarking ? Number(editForm.negativeMarks) : 0,
    }).eq('id', editing.id)

    setSaving(false)
    if (updateError) {
      setEditError(updateError.message)
      return
    }
    setEditing(null)
    setNotice('Test details updated.')
    await loadTests()
  }

  function openScheduleOptions() {
    setPublishMode('schedule')
    setScheduledDateTime('')
    setError('')
    setNotice('')
    setShowPublishOptions(true)
  }

  async function togglePublish() {
    if (!selectedTest || publishing || checking) return
    if (!selectedTest.is_published) {
      if (selectedTest.scheduled_publish_at) {
        openScheduleOptions()
      } else {
        void confirmPublish('now')
      }
      return
    }
    setError('')
    setNotice('')
    setPublishing(true)
    const { error: updateError } = await supabase.from('tests')
      .update({ is_published: false, scheduled_publish_at: null })
      .eq('id', selectedTest.id)
    setPublishing(false)
    if (updateError) {
      setError(updateError.message)
      return
    }
    setNotice('Test unpublished.')
    await loadTests()
  }

  async function confirmPublish(mode: 'now' | 'schedule' = publishMode) {
    if (!selectedTest || publishing || checking) return
    setError('')
    setNotice('')
    setPublishing(true)
    try {
      const result = await checkReadiness(selectedTest, true)
      setReadiness(result)
      if (!result.ready) {
        setError(`Publish नहीं हुआ। ${result.issues.join(' · ')}. सभी Questions की जरूरी जानकारी पूरी और Approved होना आवश्यक है।`)
        return
      }

      let scheduledAt: string | null = null
      if (mode === 'schedule') {
        if (!scheduledDateTime) {
          setError('Publish की तारीख और समय चुनें।')
          return
        }
        // datetime-local value is interpreted explicitly as India Standard Time.
        const parsed = new Date(`${scheduledDateTime}:00+05:30`)
        if (Number.isNaN(parsed.getTime()) || parsed.getTime() <= Date.now()) {
          setError('Schedule का समय वर्तमान समय से आगे होना चाहिए।')
          return
        }
        scheduledAt = parsed.toISOString()
      }

      const { error: updateError } = await supabase.from('tests')
        .update({
          is_published: mode === 'now',
          scheduled_publish_at: scheduledAt,
        })
        .eq('id', selectedTest.id)
      if (updateError) {
        setError(updateError.message)
        return
      }
      setShowPublishOptions(false)
      setNotice(mode === 'now'
        ? 'Test successfully published.'
        : 'Test schedule हो गया। निर्धारित समय पर अपने-आप publish होगा।')
      await loadTests()
    } catch (publishError) {
      setError(publishError instanceof Error ? publishError.message : 'Publish के दौरान समस्या आई। कृपया दोबारा प्रयास करें।')
    } finally {
      setPublishing(false)
    }
  }

  async function duplicateSelectedTest(source: TestRecord) {
    if (duplicating) return
    setDuplicating(true)
    setError('')
    setNotice('')

    const baseEn = (source.title_en || source.title).trim()
    const baseHi = (source.title_hi || source.title).trim()
    const { data, error: insertError } = await supabase
      .from('tests')
      .insert({
        title: `${baseEn} (Copy)`,
        title_en: `${baseEn} (Copy)`,
        title_hi: `${baseHi} (कॉपी)`,
        description: source.description,
        test_type: source.test_type,
        original_exam_name: source.original_exam_name,
        original_exam_year: source.original_exam_year,
        exam_shift: source.exam_shift,
        subject_id: source.subject_id,
        topic_id: source.topic_id,
        duration_minutes: source.duration_minutes,
        total_questions: source.total_questions,
        total_marks: source.total_marks,
        negative_marking: source.negative_marking,
        negative_marks: source.negative_marks,
        price: source.price,
        is_published: false,
      })
      .select('id')
      .single()

    setDuplicating(false)
    if (insertError) {
      setError(insertError.message)
      return
    }
    await loadTests()
    if (data?.id) {
      setSelectedTestId(data.id)
    }
    setNotice('Test duplicated as Draft. You can now edit its details or add questions below.')
  }

  const counts = {
    total: tests.length,
    published: tests.filter(test => test.is_published).length,
    drafts: tests.filter(test => !test.is_published).length,
    pyq: tests.filter(test => categoryForTest(test.test_type) === 'pyq').length,
  }

  const inputStyle: CSSProperties = {
    width: '100%', boxSizing: 'border-box', padding: '11px 12px',
    border: '1px solid var(--admin-input-border)', borderRadius: 9,
    background: 'var(--admin-input-bg, var(--admin-surface))',
    color: 'var(--admin-text)', fontSize: 14,
  }
  const labelStyle: CSSProperties = {
    display: 'grid', gap: 6, color: 'var(--admin-label)', fontSize: 13, fontWeight: 650,
  }

  return (
    <main className="tk-studio">
      <style>{`
        .tk-studio{color:var(--admin-text);display:grid;gap:10px;min-width:0}
        .tk-studio *{box-sizing:border-box}
        .tk-studio-hero{display:flex;justify-content:space-between;align-items:center;gap:12px;flex-wrap:wrap;padding:12px 16px;border:1px solid var(--admin-border);border-radius:16px;background:linear-gradient(120deg,var(--admin-surface),var(--admin-surface-soft))}
        .tk-studio-eyebrow{font-size:11px;font-weight:800;letter-spacing:.12em;color:var(--tk-primary);text-transform:uppercase}
        .tk-studio-hero h1{font-size:20px;line-height:1.2;margin:2px 0;color:var(--admin-heading)}
        .tk-studio-hero p{margin:0;color:var(--admin-muted);font-size:13px}
        .tk-studio-primary{display:inline-flex;align-items:center;justify-content:center;gap:8px;border:0;border-radius:10px;padding:11px 16px;background:var(--tk-primary);color:#fff;font-weight:750;cursor:pointer}
        .tk-studio-primary:disabled{opacity:.5;cursor:not-allowed}
        .tk-studio-stats{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:8px}
        .tk-studio-stat{display:flex;align-items:center;gap:9px;padding:8px 10px;border:1px solid var(--admin-border);border-radius:12px;background:var(--admin-surface)}
        .tk-studio-stat-icon{width:30px;height:30px;display:grid;place-items:center;border-radius:10px;background:var(--admin-surface-soft);color:var(--tk-primary)}
        .tk-studio-stat span{display:block;color:var(--admin-muted);font-size:12px}
        .tk-studio-stat strong{display:block;color:var(--admin-heading);font-size:17px;margin-top:1px}
        .tk-studio-browser{display:flex;flex-direction:column;gap:9px;align-items:stretch;min-width:0}
        .tk-studio-library,.tk-studio-canvas{min-width:0;border:1px solid var(--admin-border);border-radius:14px;background:var(--admin-surface)}
        .tk-studio-library{padding:10px 12px;position:static;width:100%;}
        .tk-studio-section-title{display:flex;justify-content:space-between;align-items:center;gap:10px;margin-bottom:7px}
        .tk-studio-section-title h2{font-size:15px;margin:0;color:var(--admin-heading)}
        .tk-studio-search{display:flex;align-items:center;gap:8px;padding:7px 10px;border:1px solid var(--admin-input-border);border-radius:9px;color:var(--admin-muted);margin-bottom:12px}
        .tk-studio-search input{border:0;outline:0;background:transparent;color:var(--admin-text);width:100%;min-width:0}
        .tk-studio-categories{display:flex;flex-wrap:wrap;gap:6px;margin:7px 0}
        .tk-studio-subfilters{display:flex;flex-wrap:wrap;align-items:center;gap:6px;margin:0 0 9px}
        .tk-studio-select{border:1px solid var(--admin-input-border);border-radius:999px;padding:5px 10px;background:var(--admin-surface);color:var(--admin-text);font-size:11px;font-weight:700;cursor:pointer}
        .tk-studio-clear{border:1px dashed var(--admin-border);border-radius:999px;padding:5px 9px;background:transparent;color:var(--tk-primary);font-size:11px;font-weight:700;cursor:pointer}
        .tk-studio-chip{border:1px solid var(--admin-border);border-radius:999px;padding:6px 9px;background:var(--admin-surface-soft);color:var(--admin-muted);font-size:11px;font-weight:700;cursor:pointer}
        .tk-studio-chip.active{background:var(--tk-primary-soft);border-color:var(--tk-primary);color:var(--tk-heading)}
        .tk-studio-list{display:flex;gap:8px;max-height:none;overflow-x:auto;overflow-y:hidden;padding:2px 1px 5px;scrollbar-width:thin}
        .tk-studio-test{display:grid;gap:5px;text-align:left;flex:0 0 220px;min-width:190px;padding:9px 10px;border:1px solid var(--admin-border);border-radius:10px;background:var(--admin-surface);color:var(--admin-text);cursor:pointer}
        .tk-studio-test.active{border-color:var(--tk-primary);background:var(--admin-surface-soft);box-shadow:inset 3px 0 var(--tk-primary)}
        .tk-studio-test strong{font-size:13px;color:var(--admin-heading);line-height:1.35}
        .tk-studio-test small{font-size:11px;color:var(--admin-muted)}
        .tk-studio-test-meta{display:flex;align-items:center;justify-content:space-between;gap:8px}
        .tk-studio-status{font-size:10px;font-weight:800;padding:4px 7px;border-radius:99px;background:var(--admin-surface-soft);color:var(--admin-muted)}
        .tk-studio-status.live{background:var(--tk-success-bg);color:var(--tk-success-text)}
        .tk-studio-canvas{padding:14px;width:100%;min-width:0}
        .tk-studio-empty{min-height:420px;display:grid;place-items:center;text-align:center;padding:30px}
        .tk-studio-empty-icon{width:58px;height:58px;border-radius:16px;background:var(--admin-surface-soft);color:var(--tk-primary);display:grid;place-items:center;margin:0 auto 14px}
        .tk-studio-empty h2{margin:0 0 7px;color:var(--admin-heading);font-size:19px}
        .tk-studio-empty p{max-width:390px;margin:0 auto 16px;color:var(--admin-muted);font-size:13px}
        .tk-studio-test-head{display:flex;align-items:flex-start;justify-content:space-between;gap:12px;flex-wrap:wrap;padding-bottom:15px;border-bottom:1px solid var(--admin-border);margin-bottom:14px}
        .tk-studio-test-head h2{font-size:19px;margin:5px 0;color:var(--admin-heading)}
        .tk-studio-test-head p{font-size:12px;color:var(--admin-muted);margin:0}
        .tk-studio-actions{display:flex;gap:7px;flex-wrap:wrap}
        .tk-studio-secondary{display:inline-flex;align-items:center;justify-content:center;gap:7px;border:1px solid var(--admin-input-border);border-radius:9px;padding:9px 11px;background:var(--admin-surface);color:var(--admin-text);font-size:12px;font-weight:700;cursor:pointer}
        .tk-studio-metrics{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:9px;margin-bottom:17px}
        .tk-studio-metric{padding:11px;border:1px solid var(--admin-border);border-radius:10px;background:var(--admin-surface-soft)}
        .tk-studio-metric span{display:block;color:var(--admin-muted);font-size:11px}
        .tk-studio-metric strong{display:block;color:var(--admin-heading);font-size:17px;margin-top:4px}
        .tk-studio-question-heading{display:flex;align-items:center;justify-content:space-between;gap:10px;flex-wrap:wrap;margin:12px 0}
        .tk-studio-question-heading h3{margin:0;font-size:16px;color:var(--admin-heading)}
        .tk-studio-publish{display:grid;grid-template-columns:minmax(0,1fr) auto;align-items:center;gap:14px;margin-top:18px;padding:15px;border:1px solid var(--admin-border);border-radius:12px;background:var(--admin-surface-soft)}
        .tk-studio-publish h3{margin:0 0 5px;font-size:14px;color:var(--admin-heading)}
        .tk-studio-publish p{margin:0;color:var(--admin-muted);font-size:12px}
        .tk-studio-alert{padding:11px 13px;border-radius:9px;background:var(--admin-surface-soft);border:1px solid var(--admin-border);color:var(--admin-text);font-size:13px}
        .tk-studio-alert.error{border-color:var(--tk-danger,#d55);color:var(--tk-danger-text,#b33)}
        .tk-studio-modal-backdrop{position:fixed;inset:0;z-index:1400;background:rgba(10,18,32,.58);display:grid;place-items:center;padding:16px}
        .tk-studio-modal{width:min(720px,100%);max-height:92vh;overflow:auto;border:1px solid var(--admin-border);border-radius:16px;background:var(--admin-surface);padding:20px;color:var(--admin-text)}
        .tk-studio-modal-head{display:flex;justify-content:space-between;align-items:center;gap:12px;margin-bottom:16px}
        .tk-studio-modal-head h2{font-size:18px;margin:0;color:var(--admin-heading)}
        .tk-studio-form-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px}
        @media(max-width:900px){.tk-studio-stats{grid-template-columns:repeat(4,minmax(0,1fr))}.tk-studio-library{position:static}.tk-studio-list{max-height:none;display:flex}.tk-studio-test{flex-basis:205px}}
        @media(max-width:620px){.tk-studio-stats,.tk-studio-metrics{grid-template-columns:repeat(2,minmax(0,1fr))}.tk-studio-form-grid{grid-template-columns:1fr}.tk-studio-publish{grid-template-columns:1fr}.tk-studio-hero{padding:10px 12px}.tk-studio-hero h1{font-size:19px}.tk-studio-list{display:flex}.tk-studio-test{flex-basis:190px}.tk-studio-canvas{padding:10px}}
      `}</style>

      <header className="tk-studio-hero">
        <div>
          <div className="tk-studio-eyebrow">TESTKOSH · ADMIN WORKSPACE</div>
          <h1>Test Studio</h1>
          <p>एक ही जगह Test बनाएँ, Questions तैयार करें, Verify करें और Publish करें।</p>
        </div>
        <button type="button" className="tk-studio-primary" onClick={requestCreate}>
          <Plus size={17} /> Create New Test
        </button>
      </header>

      <section className="tk-studio-stats" aria-label="Test overview">
        <div className="tk-studio-stat"><div className="tk-studio-stat-icon"><Layers3 size={19} /></div><div><span>Total Tests</span><strong>{counts.total}</strong></div></div>
        <div className="tk-studio-stat"><div className="tk-studio-stat-icon"><Send size={19} /></div><div><span>Published</span><strong>{counts.published}</strong></div></div>
        <div className="tk-studio-stat"><div className="tk-studio-stat-icon"><Clock3 size={19} /></div><div><span>Drafts</span><strong>{counts.drafts}</strong></div></div>
        <div className="tk-studio-stat"><div className="tk-studio-stat-icon"><ShieldCheck size={19} /></div><div><span>PYQ Papers</span><strong>{counts.pyq}</strong></div></div>
      </section>

      {notice && <div className="tk-studio-alert">{notice}</div>}
      {error && <div className="tk-studio-alert error"><AlertCircle size={15} style={{ verticalAlign: 'middle', marginRight: 6 }} />{error}</div>}

      <section className="tk-studio-browser">
        <aside className="tk-studio-library">
          <div className="tk-studio-section-title">
            <h2>Test Library</h2>
            <button type="button" className="tk-studio-secondary" onClick={() => void loadTests()} disabled={loading} title="Refresh tests"><RefreshCw size={14} /></button>
          </div>
          <div className="tk-studio-search">
            <Search size={15} />
            <input value={search} onChange={event => setSearch(event.target.value)} placeholder="Search tests..." />
            {search && (
              <button
                type="button"
                aria-label="Clear test search"
                onClick={() => setSearch('')}
                style={{ border: 0, background: 'transparent', color: 'var(--admin-muted)', cursor: 'pointer', display: 'grid', placeItems: 'center', padding: 2 }}
              >
                <X size={14} />
              </button>
            )}
          </div>
          <div className="tk-studio-categories">
            {categories.map(item => (
              <button key={item.id} type="button" className={`tk-studio-chip ${activeCategory === item.id ? 'active' : ''}`} onClick={() => setActiveCategory(item.id as BankCategory | 'all')}>
                {item.short}
              </button>
            ))}
          </div>
          <div className="tk-studio-subfilters" aria-label="Status and year filters">
            <button type="button" className={`tk-studio-chip ${publishFilter === 'all' ? 'active' : ''}`} onClick={() => setPublishFilter('all')}>
              All Status ({counts.total})
            </button>
            <button type="button" className={`tk-studio-chip ${publishFilter === 'published' ? 'active' : ''}`} onClick={() => setPublishFilter('published')}>
              Published ({counts.published})
            </button>
            <button type="button" className={`tk-studio-chip ${publishFilter === 'draft' ? 'active' : ''}`} onClick={() => setPublishFilter('draft')}>
              Drafts ({counts.drafts})
            </button>
            {availableYears.length > 0 && (
              <select
                className="tk-studio-select"
                aria-label="Filter tests by exam year"
                value={yearFilter}
                onChange={event => setYearFilter(event.target.value)}
              >
                <option value="all">All Years</option>
                {availableYears.map(year => (
                  <option key={year} value={String(year)}>{year}</option>
                ))}
              </select>
            )}
            {hasLibraryFilters && (
              <button
                type="button"
                className="tk-studio-clear"
                onClick={() => {
                  setActiveCategory('all')
                  setPublishFilter('all')
                  setYearFilter('all')
                  setSearch('')
                }}
              >
                Clear Filters
              </button>
            )}
          </div>
          <div className="tk-studio-list">
            {loading ? <div className="tk-studio-alert">Loading tests...</div> : visibleTests.length === 0 ? (
              <div className="tk-studio-alert">
                {hasLibraryFilters
                  ? 'इस Filter में कोई Test नहीं मिला। ऊपर Clear Filters दबाएँ।'
                  : 'इस Category में Test नहीं है। ऊपर Create New Test दबाएँ।'}
              </div>
            ) : visibleTests.map(test => (
              <button key={test.id} type="button" className={`tk-studio-test ${selectedTestId === test.id ? 'active' : ''}`} onClick={() => { setSelectedTestId(test.id); setNotice(''); setError('') }}>
                <div className="tk-studio-test-meta"><small>{categoryLabel(test.test_type)}</small><span className={`tk-studio-status ${test.is_published ? 'live' : ''}`}>{test.is_published ? 'PUBLISHED' : test.scheduled_publish_at ? 'SCHEDULED' : 'DRAFT'}</span></div>
                <strong>{test.title_hi || test.title_en || test.title}</strong>
                <small>{test.original_exam_name ? `${test.original_exam_name}${test.original_exam_year ? ` · ${test.original_exam_year}` : ''}` : `${test.total_questions} Questions · ${test.duration_minutes} min`}</small>
              </button>
            ))}
          </div>
        </aside>

        <section className="tk-studio-canvas">
          {!selectedTest ? (
            <div className="tk-studio-empty">
              <div>
                <div className="tk-studio-empty-icon"><FileQuestion size={27} /></div>
                <h2>Choose a Test to get started</h2>
                <p>बाईं ओर Test Library से कोई Test चुनें या नई Category में नया Test बनाएँ। Questions, Verification और Publish इसी Workspace में होंगे।</p>
                <button type="button" className="tk-studio-primary" onClick={requestCreate}><Plus size={16} /> Create Test</button>
              </div>
            </div>
          ) : (
            <>
              <div className="tk-studio-test-head">
                <div>
                  <div className="tk-studio-eyebrow">{categoryLabel(selectedTest.test_type)}</div>
                  <h2>{selectedTest.title_hi || selectedTest.title_en || selectedTest.title}</h2>
                  <p>{selectedTest.original_exam_name ? `${selectedTest.original_exam_name}${selectedTest.original_exam_year ? ` · ${selectedTest.original_exam_year}` : ''}` : 'Test workspace'} · {selectedTest.is_published ? 'Published' : 'Draft'}</p>
                </div>
                <div className="tk-studio-actions">
                  {(selectedTest.test_type === 'practice_test' || selectedTest.test_type === 'mock_test') && (
                    <button
                      type="button"
                      className="tk-studio-secondary"
                      onClick={async () => {
                        const next = selectedTest.test_type === 'mock_test' ? 'practice_test' : 'mock_test'
                        const { error: typeError } = await supabase.from('tests').update({ test_type: next }).eq('id', selectedTest.id)
                        if (typeError) {
                          setError(typeError.message)
                          return
                        }
                        await loadTests()
                        setNotice(next === 'mock_test' ? 'Test अब Mock Test है।' : 'Test अब MCQ Practice में है।')
                      }}
                    >
                      {selectedTest.test_type === 'mock_test' ? 'MCQ Practice बनाएँ' : 'Mock Test बनाएँ'}
                    </button>
                  )}
                  <button type="button" className="tk-studio-secondary" onClick={() => startEdit(selectedTest)}><Pencil size={14} /> Edit Details</button>
                  <button type="button" className="tk-studio-secondary" disabled={duplicating} onClick={() => void duplicateSelectedTest(selectedTest)}><Copy size={14} /> {duplicating ? 'Duplicating...' : 'Duplicate'}</button>
                  <button type="button" className="tk-studio-secondary" onClick={() => { setSelectedTestId(''); setReadiness(emptyReadiness) }}><X size={14} /> Close</button>
                </div>
              </div>

              <div className="tk-studio-metrics">
                <div className="tk-studio-metric"><span>Duration</span><strong>{selectedTest.duration_minutes} min</strong></div>
                <div className="tk-studio-metric"><span>Questions Required</span><strong>{selectedTest.total_questions}</strong></div>
                <div className="tk-studio-metric"><span>Total Marks</span><strong>{selectedTest.total_marks}</strong></div>
                <div className="tk-studio-metric"><span>Negative Marking</span><strong>{selectedTest.negative_marking ? selectedTest.negative_marks : 'Off'}</strong></div>
              </div>

              <div className="tk-studio-question-heading">
                <h3>{categoryLabel(selectedTest.test_type)} Question Folder</h3>
                <span style={{ color: 'var(--admin-muted)', fontSize: 11 }}>इसी Category के Questions · CSV · Manual Entry · Preview · Edit & Save</span>
              </div>
              <QuestionBankAdvanced
                key={selectedTest.id}
                testId={selectedTest.id}
                category={selectedTestCategory}
                subjectId={selectedTest.subject_id ?? undefined}
                topicId={selectedTest.topic_id ?? undefined}
                onComplete={() => { void loadTests(); void checkReadiness(selectedTest, true).catch(() => undefined) }}
              />

              <section className="tk-studio-publish">
                <div>
                  <h3><ShieldCheck size={16} style={{ verticalAlign: 'middle', marginRight: 6 }} />Publish Test</h3>
                  <p>
                    Active: {readiness.active}/{selectedTest.total_questions} ·
                    Approved: {readiness.approved}/{selectedTest.total_questions} ·
                    Marks: {readiness.marks}/{selectedTest.total_marks}
                  </p>
                  {selectedTest.scheduled_publish_at && !selectedTest.is_published && <p style={{ color: 'var(--tk-primary)', marginTop: 5 }}>Scheduled: {new Intl.DateTimeFormat('en-IN', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'Asia/Kolkata' }).format(new Date(selectedTest.scheduled_publish_at))} IST · <button type="button" className="tk-studio-clear" onClick={() => { setPublishMode('schedule'); setScheduledDateTime(new Intl.DateTimeFormat('sv-SE', { timeZone: 'Asia/Kolkata', year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' }).format(new Date(selectedTest.scheduled_publish_at!).getTime()).replace(' ', 'T')); setShowPublishOptions(true) }}>Change schedule</button></p>}
                  {readiness.ready
                    ? <p style={{ color: 'var(--tk-success-text)', marginTop: 5 }}>सभी Questions तैयार हैं। Test Publish किया जा सकता है।</p>
                    : <p style={{ marginTop: 5 }}>Publish के लिए सभी Questions Active और Approved होने चाहिए। Edit Question में Save करने पर जरूरी जानकारी की automatic validation होगी।</p>}
                  {readiness.issues.length > 0 && <small style={{ display: 'block', marginTop: 5, color: 'var(--admin-muted)' }}>{readiness.issues.join(' · ')}</small>}
                </div>
                <div className="tk-studio-actions">
                  {selectedTest.is_published ? (
                    <button type="button" className="tk-studio-primary" disabled={checking || publishing} onClick={() => void togglePublish()}>
                      {publishing ? 'Please wait...' : 'Unpublish Test'}
                    </button>
                  ) : (
                    <>
                      <button type="button" className="tk-studio-primary" disabled={checking || publishing} onClick={() => selectedTest.scheduled_publish_at ? openScheduleOptions() : void confirmPublish('now')}>
                        {publishing ? 'Please wait...' : selectedTest.scheduled_publish_at ? 'Manage Schedule' : <><ShieldCheck size={15} /> Verify & Publish</>}
                      </button>
                      {!selectedTest.scheduled_publish_at && (
                        <button type="button" className="tk-studio-secondary" disabled={checking || publishing} onClick={openScheduleOptions}>
                          <CalendarDays size={14} /> Schedule
                        </button>
                      )}
                    </>
                  )}
                </div>
              </section>
            </>
          )}
        </section>
      </section>

      {showPublishOptions && selectedTest && (
        <div className="tk-studio-modal-backdrop" role="presentation" onMouseDown={event => { if (event.target === event.currentTarget && !publishing) setShowPublishOptions(false) }}>
          <section className="tk-studio-modal" role="dialog" aria-modal="true" aria-labelledby="tk-studio-publish-title" style={{ maxWidth: 520 }}>
            <div className="tk-studio-modal-head">
              <div><div className="tk-studio-eyebrow">TEST PUBLICATION</div><h2 id="tk-studio-publish-title" style={{ margin: '4px 0 0' }}>Schedule Test</h2></div>
              <button type="button" className="tk-studio-secondary" onClick={() => setShowPublishOptions(false)} disabled={publishing}><X size={15} /> Close</button>
            </div>
            {error && <div className="tk-studio-alert error">{error}</div>}
            <div style={{ display: 'grid', gap: 12 }}>
              <label style={labelStyle}>Publish Date & Time (IST)
                <input style={inputStyle} type="datetime-local" value={scheduledDateTime} onChange={event => setScheduledDateTime(event.target.value)} />
              </label>
              <p style={{ margin: 0, color: 'var(--admin-muted)', fontSize: 12 }}>Schedule सेव करने से पहले Questions, Approval और Total Marks की जाँच होगी। तय समय तक Test Students को नहीं दिखेगा।</p>
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8 }}>
                <button type="button" className="tk-studio-secondary" onClick={() => setShowPublishOptions(false)} disabled={publishing}>Cancel</button>
                <button type="button" className="tk-studio-primary" onClick={() => void confirmPublish('schedule')} disabled={publishing || checking}>{publishing ? 'Please wait...' : 'Verify & Schedule'}</button>
              </div>
            </div>
          </section>
        </div>
      )}

      {showCategoryPicker && (
        <div className="tk-studio-modal-backdrop" role="presentation" onMouseDown={event => { if (event.target === event.currentTarget) setShowCategoryPicker(false) }}>
          <section className="tk-studio-modal" role="dialog" aria-modal="true" aria-labelledby="tk-studio-category-title">
            <div className="tk-studio-modal-head">
              <div><div className="tk-studio-eyebrow">NEW TEST</div><h2 id="tk-studio-category-title" style={{ margin: '4px 0 0', color: 'var(--admin-heading)' }}>Select Test Category</h2></div>
              <button type="button" className="tk-studio-secondary" onClick={() => setShowCategoryPicker(false)}><X size={15} /> Close</button>
            </div>
            <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(190px,1fr))', gap: 10 }}>
              {categories.filter(item => item.id !== 'all').map(item => {
                const CategoryIcon = item.icon
                return <button key={item.id} type="button" className="tk-studio-test" onClick={() => { setShowCategoryPicker(false); startCreate(item.id as BankCategory) }} style={{ minHeight: 92, alignContent: 'center' }}>
                  <span style={{ display: 'flex', alignItems: 'center', gap: 9, color: 'var(--tk-primary)' }}><CategoryIcon size={19} /><strong>{item.label}</strong></span>
                  <small>{item.id === 'pyq' ? 'CET, RAS, REET, Police papers' : item.id === 'mcq' ? 'General practice and mock tests' : item.id === 'subject_topic' ? 'Choose subject and topic' : item.id === 'current_affairs' ? 'Rajasthan or India' : 'Short daily tests'}</small>
                </button>
              })}
            </div>
          </section>
        </div>
      )}

      {showCreate && <CreateCategoryTestForm category={createCategory} onCancel={() => setShowCreate(false)} onCreated={created => void handleCreated(created)} />}

      {editing && (
        <div className="tk-studio-modal-backdrop" role="presentation" onMouseDown={event => { if (event.target === event.currentTarget && !saving) setEditing(null) }}>
          <section className="tk-studio-modal" role="dialog" aria-modal="true" aria-labelledby="tk-studio-edit-title">
            <div className="tk-studio-modal-head">
              <h2 id="tk-studio-edit-title">Edit Test Details</h2>
              <button type="button" className="tk-studio-secondary" onClick={() => setEditing(null)} disabled={saving}><X size={15} /> Close</button>
            </div>
            {editError && <div className="tk-studio-alert error">{editError}</div>}
            <form onSubmit={event => void saveEdit(event)} style={{ display: 'grid', gap: 13 }}>
              <div className="tk-studio-form-grid">
                <label style={labelStyle}>Test Name (Hindi) *<input style={inputStyle} value={editForm.titleHi} onChange={event => setEditForm(old => ({ ...old, titleHi: event.target.value }))} required /></label>
                <label style={labelStyle}>Test Name (English) *<input style={inputStyle} value={editForm.titleEn} onChange={event => setEditForm(old => ({ ...old, titleEn: event.target.value }))} required /></label>
                {(editing.test_type === 'pyq' || editing.test_type === 'current_affairs') && <label style={labelStyle}>Folder Name *<input style={inputStyle} value={editForm.folder} onChange={event => setEditForm(old => ({ ...old, folder: event.target.value }))} required /></label>}
                {editing.test_type === 'pyq' && <><label style={labelStyle}>Exam Year<input style={inputStyle} type="number" value={editForm.year} onChange={event => setEditForm(old => ({ ...old, year: event.target.value }))} /></label><label style={labelStyle}>Shift<input style={inputStyle} value={editForm.shift} onChange={event => setEditForm(old => ({ ...old, shift: event.target.value }))} /></label></>}
                <label style={labelStyle}>Duration (Minutes) *<input style={inputStyle} type="number" min="1" value={editForm.duration} onChange={event => setEditForm(old => ({ ...old, duration: event.target.value }))} required /></label>
                <label style={labelStyle}>Total Questions *<input style={inputStyle} type="number" min="1" value={editForm.questions} onChange={event => setEditForm(old => ({ ...old, questions: event.target.value }))} required /></label>
                <label style={labelStyle}>Total Marks *<input style={inputStyle} type="number" min="1" value={editForm.marks} onChange={event => setEditForm(old => ({ ...old, marks: event.target.value }))} required /></label>
                <label style={labelStyle}>Negative Marks<input style={inputStyle} type="number" step="any" min="0" value={editForm.negativeMarks} onChange={event => setEditForm(old => ({ ...old, negativeMarks: event.target.value }))} disabled={!editForm.negativeMarking} /></label>
              </div>
              <label style={labelStyle}>Description<textarea style={{ ...inputStyle, minHeight: 75, resize: 'vertical' }} value={editForm.description} onChange={event => setEditForm(old => ({ ...old, description: event.target.value }))} /></label>
              <label style={{ display: 'flex', alignItems: 'center', gap: 9, color: 'var(--admin-text)', fontSize: 13 }}><input type="checkbox" checked={editForm.negativeMarking} onChange={event => setEditForm(old => ({ ...old, negativeMarking: event.target.checked }))} /> Enable Negative Marking</label>
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8 }}>
                <button type="button" className="tk-studio-secondary" onClick={() => setEditing(null)} disabled={saving}>Cancel</button>
                <button type="submit" className="tk-studio-primary" disabled={saving}>{saving ? 'Saving...' : 'Save Changes'}</button>
              </div>
            </form>
          </section>
        </div>
      )}
    </main>
  )
}