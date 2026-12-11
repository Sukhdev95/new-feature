import { useEffect, useState } from 'react'
import { supabase } from '../../lib/supabase'
import type { BankCategory } from './questionBank.types'

export type BankTest = {
  id: string
  title: string
  title_hi: string | null
  title_en: string | null
  test_type: string | null
  original_exam_name: string | null
  original_exam_year: number | null
  subject_id: string | null
  topic_id: string | null
}

const CATEGORY_CARDS: { id: BankCategory; title: string; subtitle: string; icon: string }[] = [
  { id: 'pyq', title: 'PYQ Exam', subtitle: 'CET, RAS, REET, Police आदि', icon: '📚' },
  { id: 'mcq', title: 'MCQ Practice', subtitle: 'General MCQ Practice Tests', icon: '📝' },
  { id: 'subject_topic', title: 'Subject Based Topic Test', subtitle: 'Subject → Topic → Test', icon: '📖' },
  { id: 'current_affairs', title: 'Current Affairs', subtitle: 'Rajasthan और India', icon: '📰' },
  { id: 'daily_quiz', title: 'Daily Quiz', subtitle: 'Daily Quiz Tests', icon: '📅' },
]

const CURRENT_YEAR = new Date().getFullYear()

function categoryTestType(category: BankCategory) {
  if (category === 'pyq') return 'pyq'
  if (category === 'mcq') return 'practice_test'
  if (category === 'subject_topic') return 'topic_test'
  if (category === 'current_affairs') return 'current_affairs'
  return 'daily_quiz'
}

export function CreateCategoryTestForm({ category, initialFolderName = '', onCancel, onCreated }: {
  category: BankCategory
  initialFolderName?: string
  onCancel: () => void
  onCreated: (test: BankTest) => void
}) {
  const [titleHi, setTitleHi] = useState('')
  const [titleEn, setTitleEn] = useState('')
  const [examName, setExamName] = useState(initialFolderName)
  const [examYear, setExamYear] = useState('')
  const [examShift, setExamShift] = useState('')
  const [duration, setDuration] = useState('30')
  const [totalQuestions, setTotalQuestions] = useState('30')
  const [totalMarks, setTotalMarks] = useState('30')
  const [negativeMarking, setNegativeMarking] = useState(false)
  const [negativeMarks, setNegativeMarks] = useState('0')
  const [description, setDescription] = useState('')
  const [subjects, setSubjects] = useState<Array<{ id: string; name: string; name_hi?: string | null; name_en?: string | null }>>([])
  const [topics, setTopics] = useState<Array<{ id: string; subject_id: string; name: string; name_hi?: string | null; name_en?: string | null }>>([])
  const [subjectId, setSubjectId] = useState('')
  const [topicId, setTopicId] = useState('')
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  const categoryTitle = category === 'pyq' ? 'PYQ Paper' : category === 'mcq' ? 'MCQ Practice Test' : category === 'subject_topic' ? 'Subject Based Topic Test' : category === 'current_affairs' ? 'Current Affairs Test' : 'Daily Quiz'
  const isPyq = category === 'pyq'
  const isCurrentAffairs = category === 'current_affairs'
  const isSubjectTopic = category === 'subject_topic'

  useEffect(() => {
    if (!isSubjectTopic) return
    let active = true
    void supabase.from('subjects').select('id,name,name_hi,name_en').order('name').then(({ data, error }) => {
      if (!active) return
      if (error) setError(`Subjects Load Error: ${error.message}`)
      else setSubjects(data || [])
    })
    return () => { active = false }
  }, [isSubjectTopic])

  useEffect(() => {
    let active = true
    if (!isSubjectTopic || !subjectId) {
      Promise.resolve().then(() => {
        if (active) { setTopics([]); setTopicId('') }
      })
      return () => { active = false }
    }
    void supabase.from('topics').select('id,subject_id,name,name_hi,name_en').eq('subject_id', subjectId).order('sort_order').then(({ data, error }) => {
      if (!active) return
      if (error) setError(`Topics Load Error: ${error.message}`)
      else setTopics(data || [])
    })
    return () => { active = false }
  }, [isSubjectTopic, subjectId])

  async function handleSubmit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (saving) return
    setError('')

    const year = examYear.trim() ? Number(examYear) : null
    if (year !== null && (!Number.isInteger(year) || year < 1900 || year > new Date().getFullYear())) {
      setError('Exam Year खाली छोड़ सकते हैं; भरने पर सही वर्ष दर्ज करें।')
      return
    }
    if (isPyq && !examName.trim()) {
      setError('PYQ के लिए Exam Folder Name आवश्यक है।')
      return
    }
    if (isSubjectTopic && (!subjectId || !topicId)) {
      setError('Subject Based Topic Test के लिए Subject और Topic दोनों चुनना जरूरी है।')
      return
    }
    if (isCurrentAffairs && !['rajasthan', 'india'].includes(examName.trim().toLowerCase())) {
      setError('Current Affairs के लिए Rajasthan या India Folder चुनें।')
      return
    }
    if (Number(duration) < 1 || Number(totalQuestions) < 1 || Number(totalMarks) <= 0) {
      setError('Duration, Total Questions और Total Marks सही दर्ज करें।')
      return
    }
    if (negativeMarking && (Number(negativeMarks) < 0 || Number(negativeMarks) > Number(totalMarks))) {
      setError('Negative Marks शून्य से कम या Total Marks से अधिक नहीं हो सकते।')
      return
    }

    setSaving(true)
    const payload = {
      title: titleEn.trim(),
      title_hi: titleHi.trim(),
      title_en: titleEn.trim(),
      original_exam_name: (isPyq || isCurrentAffairs) ? examName.trim() : null,
      original_exam_year: isPyq ? year : null,
      exam_shift: isPyq ? (examShift.trim() || null) : null,
      description: description.trim() || null,
      duration_minutes: Number(duration),
      total_questions: Number(totalQuestions),
      total_marks: Number(totalMarks),
      negative_marking: negativeMarking,
      negative_marks: negativeMarking ? Number(negativeMarks) : 0,
      subject_id: isSubjectTopic ? subjectId : null,
      topic_id: isSubjectTopic ? topicId : null,
      price: 0,
      is_published: false,
      test_type: categoryTestType(category),
    }

    const { data, error: saveError } = await supabase
      .from('tests')
      .insert(payload)
      .select('id,title,title_hi,title_en,test_type,original_exam_name,original_exam_year,subject_id,topic_id')
      .single()

    setSaving(false)
    if (saveError) {
      setError(saveError.message)
      return
    }
    onCreated(data as BankTest)
  }

  const fieldStyle: React.CSSProperties = {
    width: '100%', padding: '10px 12px', border: '1px solid var(--admin-input-border)',
    borderRadius: 8, fontSize: 14, boxSizing: 'border-box',
  }
  const labelStyle: React.CSSProperties = {
    display: 'grid', gap: 6, fontSize: 13, fontWeight: 600, color: 'var(--admin-label)',
  }

  return <div className="q-preview-overlay" style={{ zIndex: 1300 }}>
    <div className="q-preview-modal" style={{ width: 'min(720px, 96vw)', maxHeight: '92vh', overflowY: 'auto' }}>
      <div className="q-preview-heading">
        <h3>नया {categoryTitle} बनाएँ</h3>
        <button type="button" onClick={onCancel} disabled={saving}>×</button>
      </div>
      {error && <div className="q-advanced-error">{error}</div>}
      <form onSubmit={handleSubmit} style={{ display: 'grid', gap: 14 }}>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(230px,1fr))', gap: 12 }}>
          <label style={labelStyle}>Test Name (Hindi) *
            <input style={fieldStyle} value={titleHi} onChange={event => setTitleHi(event.target.value)} required disabled={saving} placeholder="हिंदी में Test का नाम" />
          </label>
          <label style={labelStyle}>Test Name (English) *
            <input style={fieldStyle} value={titleEn} onChange={event => setTitleEn(event.target.value)} required disabled={saving} placeholder="Enter test name" />
          </label>
        </div>
        {isPyq && <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(200px,1fr))', gap: 12 }}>
          <label style={labelStyle}>Exam Folder Name *
            <input style={fieldStyle} value={examName} onChange={event => setExamName(event.target.value)} required disabled={saving} placeholder="CET, RAS, REET, Rajasthan Police..." />
          </label>
          <label style={labelStyle}>Exam Year
            <input style={fieldStyle} type="number" min="1900" max={CURRENT_YEAR} value={examYear} onChange={event => setExamYear(event.target.value)} disabled={saving} placeholder="2024" />
          </label>
          <label style={labelStyle}>Shift / Paper
            <input style={fieldStyle} value={examShift} onChange={event => setExamShift(event.target.value)} disabled={saving} placeholder="Shift 1 / Paper 2" />
          </label>
        </div>}
        {isSubjectTopic && <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(220px,1fr))', gap: 12 }}>
          <label style={labelStyle}>Subject *
            <select style={fieldStyle} value={subjectId} onChange={event => { setSubjectId(event.target.value); setTopicId('') }} required disabled={saving}>
              <option value="">Select Subject</option>
              {subjects.map(subject => <option key={subject.id} value={subject.id}>{subject.name_hi || subject.name} / {subject.name_en || subject.name}</option>)}
            </select>
          </label>
          <label style={labelStyle}>Topic *
            <select style={fieldStyle} value={topicId} onChange={event => setTopicId(event.target.value)} required disabled={saving || !subjectId}>
              <option value="">Select Topic</option>
              {topics.map(topic => <option key={topic.id} value={topic.id}>{topic.name_hi || topic.name} / {topic.name_en || topic.name}</option>)}
            </select>
          </label>
        </div>}
        {isCurrentAffairs && <label style={labelStyle}>Folder *
          <select style={fieldStyle} value={examName} onChange={event => setExamName(event.target.value)} required disabled={saving}>
            <option value="">Select Folder</option><option value="Rajasthan">Rajasthan</option><option value="India">India</option>
          </select>
        </label>}
        <label style={labelStyle}>Description
          <textarea style={{ ...fieldStyle, minHeight: 72 }} value={description} onChange={event => setDescription(event.target.value)} disabled={saving} />
        </label>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(140px,1fr))', gap: 12 }}>
          <label style={labelStyle}>Duration (Minutes) *
            <input style={fieldStyle} type="number" min="1" value={duration} onChange={event => setDuration(event.target.value)} required disabled={saving} />
          </label>
          <label style={labelStyle}>Total Questions *
            <input style={fieldStyle} type="number" min="1" value={totalQuestions} onChange={event => setTotalQuestions(event.target.value)} required disabled={saving} />
          </label>
          <label style={labelStyle}>Total Marks *
            <input style={fieldStyle} type="number" min="1" value={totalMarks} onChange={event => setTotalMarks(event.target.value)} required disabled={saving} />
          </label>
        </div>
        <label style={{ ...labelStyle, display: 'flex', alignItems: 'center', gap: 8 }}>
          <input type="checkbox" checked={negativeMarking} onChange={event => setNegativeMarking(event.target.checked)} disabled={saving} />
          Negative Marking
        </label>
        {negativeMarking && <label style={labelStyle}>Negative Marks
          <input style={fieldStyle} type="number" min="0" step="0.01" value={negativeMarks} onChange={event => setNegativeMarks(event.target.value)} disabled={saving} />
        </label>}
        <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8 }}>
          <button type="button" className="q-advanced-btn" onClick={onCancel} disabled={saving}>Cancel</button>
          <button type="submit" className="q-advanced-btn q-import-btn" disabled={saving}>{saving ? 'Saving...' : '+ Create Test'}</button>
        </div>
      </form>
    </div>
  </div>
}

export function QuestionBankCategories({ onSelect, onCreated }: {
  onSelect: (category: BankCategory) => void
  onCreated: (category: BankCategory, test: BankTest) => void
}) {
  const [createCategory, setCreateCategory] = useState<BankCategory | null>(null)
  return <div className="q-advanced-panel">
    <div className="q-advanced-heading"><div><h3>Question Bank</h3><p>Questions को उसी Test Category के अनुसार Manage करें जिसमें Test बनाया गया है।</p></div></div>
    <div className="q-bank-category-grid">
      {CATEGORY_CARDS.map(card => <div key={card.id} style={{ display: 'grid', gap: 8 }}>
        <button type="button" onClick={() => onSelect(card.id)} className="q-bank-category-card">
          <span className="q-bank-category-icon">{card.icon}</span><strong>{card.title}</strong><small>{card.subtitle}</small>
        </button>
        <button type="button" className="q-advanced-btn q-import-btn" onClick={() => setCreateCategory(card.id)}>+ Create Test</button>
      </div>)}
    </div>
    {createCategory && <CreateCategoryTestForm category={createCategory} onCancel={() => setCreateCategory(null)} onCreated={test => { const category = createCategory; setCreateCategory(null); onCreated(category, test) }} />}
  </div>
}

export function QuestionBankTestList({ category, tests, loading, onBack, onSelect, onCreated }: {
  category: BankCategory
  tests: BankTest[]
  loading: boolean
  onBack: () => void
  onSelect: (id: string) => void
  onCreated: (test: BankTest) => void
}) {
  const [showCreate, setShowCreate] = useState(false)
  const title = category === 'pyq' ? 'PYQ Exam' : category === 'mcq' ? 'MCQ Practice' : category === 'subject_topic' ? 'Subject Based Topic Test' : category === 'current_affairs' ? 'Current Affairs' : 'Daily Quiz'
  return <div className="q-advanced-panel">
    <div className="q-advanced-heading"><div><h3>{title}</h3><p>इस Category में बनाए गए Test/Paper चुनें। Questions उसी Test की Mapping से दिखेंगे।</p></div>
      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
        <button type="button" className="q-advanced-btn q-import-btn" onClick={() => setShowCreate(true)}>+ नया Test बनाएँ</button>
        <button type="button" className="q-advanced-btn" onClick={onBack}>← All Categories</button>
      </div>
    </div>
    {loading ? <div className="q-advanced-empty">Loading Tests...</div> : tests.length === 0
      ? <div className="q-advanced-empty">इस Category में अभी कोई Test उपलब्ध नहीं है। ऊपर “नया Test बनाएँ” से पहला Test बनाएँ।</div>
      : <div className="q-bank-test-grid">{tests.map(item => <button key={item.id} type="button" onClick={() => onSelect(item.id)} className="q-bank-test-card">
        <strong>{item.title_hi || item.title_en || item.title}</strong>
        {item.title_en && item.title_hi && <small>{item.title_en}</small>}
        {item.original_exam_name && <small>{item.original_exam_name}{item.original_exam_year ? ` · ${item.original_exam_year}` : ''}</small>}
      </button>)}</div>}
    {showCreate && <CreateCategoryTestForm category={category} onCancel={() => setShowCreate(false)} onCreated={test => { setShowCreate(false); onCreated(test) }} />}
  </div>
}