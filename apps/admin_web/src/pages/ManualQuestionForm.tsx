import { useEffect, useMemo, useState } from 'react'
import { AlertCircle, Save, X } from 'lucide-react'
import { supabase } from '../lib/supabase'
import { uploadQuestionImages } from './questionMedia'

type Subject = { id: string; name: string }
type Topic = { id: string; subject_id: string; name: string }

type OptionValue = { hi: string; en: string }

type FormValue = {
  subject_id: string
  topic_id: string
  question_hi: string
  question_en: string
  explanation_hi: string
  explanation_en: string
  question_origin: 'practice' | 'pyq'
  original_exam_name: string
  original_exam_year: string
  source_name: string
  source_title: string
  source_url: string
  source_page: string
  marks: string
  negative_marks: string
  correct_option: string
}

const initialForm: FormValue = {
  subject_id: '',
  topic_id: '',
  question_hi: '',
  question_en: '',
  explanation_hi: '',
  explanation_en: '',
  question_origin: 'practice',
  original_exam_name: '',
  original_exam_year: '',
  source_name: '',
  source_title: '',
  source_url: '',
  source_page: '',
  marks: '1',
  negative_marks: '0',
  correct_option: 'A',
}

const initialOptions: OptionValue[] = [
  { hi: '', en: '' },
  { hi: '', en: '' },
  { hi: '', en: '' },
  { hi: '', en: '' },
]

const fieldStyle = {
  width: '100%',
  boxSizing: 'border-box' as const,
  padding: '10px 12px',
  border: '1px solid var(--admin-input-border)',
  borderRadius: '8px',
  fontSize: '14px',
  background: 'var(--admin-surface-raised)',
  color: 'var(--admin-text)',
}

const labelStyle = {
  display: 'grid',
  gap: '6px',
  fontSize: '13px',
  fontWeight: 600,
  color: 'var(--admin-label)',
}

const sectionStyle = {
  border: '1px solid var(--admin-border)',
  borderRadius: '10px',
  padding: '16px',
  marginBottom: '14px',
}

export default function ManualQuestionForm({
  testId,
  onClose,
  onSaved,
}: {
  testId?: string
  onClose: () => void
  onSaved: () => void
}) {
  const [form, setForm] = useState<FormValue>(initialForm)
  const [options, setOptions] = useState<OptionValue[]>(initialOptions)
  const [subjects, setSubjects] = useState<Subject[]>([])
  const [topics, setTopics] = useState<Topic[]>([])
  const [catalogLoading, setCatalogLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [imageFiles, setImageFiles] = useState<File[]>([])

  const filteredTopics = useMemo(
    () => topics.filter(topic => topic.subject_id === form.subject_id),
    [topics, form.subject_id],
  )

  useEffect(() => {
    let active = true

    async function loadCatalogue() {
      setCatalogLoading(true)
      const [subjectResult, topicResult] = await Promise.all([
        supabase.from('subjects').select('id,name').order('sort_order'),
        supabase.from('topics').select('id,subject_id,name').order('sort_order'),
      ])

      if (!active) return

      if (subjectResult.error || topicResult.error) {
        setError(subjectResult.error?.message || topicResult.error?.message || 'Subject / Topic लोड नहीं हो सके।')
      } else {
        setSubjects(subjectResult.data || [])
        setTopics(topicResult.data || [])

        // Builder से Subject पहले से चुना हो तो वही Default रखें।
        if (testId) {
          const { data: testRow, error: testError } = await supabase
            .from('tests')
            .select('subject_id,topic_id')
            .eq('id', testId)
            .maybeSingle()

          if (!active) return
          if (testError) {
            setError(testError.message)
          } else if (testRow?.subject_id) {
            setForm(previous => ({ ...previous, subject_id: testRow.subject_id, topic_id: testRow.topic_id || '' }))
          }
        }
      }

      if (active) setCatalogLoading(false)
    }

    void loadCatalogue()
    return () => { active = false }
  }, [testId])

  function updateField<K extends keyof FormValue>(key: K, value: FormValue[K]) {
    setForm(previous => ({
      ...previous,
      [key]: value,
      ...(key === 'subject_id' ? { topic_id: '' } : {}),
    }))
  }

  function updateOption(index: number, key: keyof OptionValue, value: string) {
    setOptions(previous => previous.map((option, optionIndex) =>
      optionIndex === index ? { ...option, [key]: value } : option,
    ))
  }

  async function handleSubmit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (saving) return

    setError('')

    if (!form.question_hi.trim() || !form.question_en.trim()) {
      setError('Question Hindi और English दोनों में भरें।')
      return
    }

    if (options.some(option => !option.hi.trim() || !option.en.trim())) {
      setError('चारों Options Hindi और English दोनों में भरें।')
      return
    }

    if (form.question_origin === 'pyq' && (
      !form.original_exam_name.trim() ||
      !/^\d{4}$/.test(form.original_exam_year) ||
      Number(form.original_exam_year) < 1950 ||
      Number(form.original_exam_year) > new Date().getFullYear()
    )) {
      setError('PYQ के लिए सही Original Exam Name और Year (चार अंक) भरें।')
      return
    }

    const marks = Number(form.marks)
    const negativeMarks = Number(form.negative_marks)

    if (!Number.isFinite(marks) || marks <= 0 || !Number.isFinite(negativeMarks) || negativeMarks < 0 || negativeMarks > marks) {
      setError('Marks शून्य से अधिक और Negative Marks, Marks से अधिक नहीं होने चाहिए।')
      return
    }

    try {
      const sourceUrl = new URL(form.source_url.trim())
      if (!['http:', 'https:'].includes(sourceUrl.protocol)) throw new Error('Invalid URL')
    } catch {
      setError('Valid HTTP/HTTPS Source URL भरें।')
      return
    }
    if (!form.source_name.trim() || !form.source_title.trim()) {
      setError('Source Name और Source Title अनिवार्य हैं।')
      return
    }

    if (!form.source_name.trim() || !form.source_title.trim()) {
      setError('Source Name और Source Title अनिवार्य हैं।')
      return
    }

    setSaving(true)
    let questionId: string | null = null
    let uploadedImagePaths: string[] = []

    try {
      // यदि Topic चुना गया हो तो उसी Topic में Hindi या English Duplicate रोकें और अगला sort_order निकालें।
      let nextSortOrder = 1
      if (form.topic_id) {
        const { data: existingQuestions, error: duplicateCheckError } = await supabase
          .from('questions')
          .select('id,question_text_hi,question_text_en')
          .eq('topic_id', form.topic_id)

        if (duplicateCheckError) throw duplicateCheckError

        const normalize = (value: string) => value.toLowerCase().replace(/\s+/g, ' ').replace(/[^\p{L}\p{N} ]/gu, '').trim()
        const newHindi = normalize(form.question_hi)
        const newEnglish = normalize(form.question_en)
        const duplicate = (existingQuestions || []).find(item =>
          (item.question_text_hi && normalize(item.question_text_hi) === newHindi) ||
          (item.question_text_en && normalize(item.question_text_en) === newEnglish),
        )

        if (duplicate) {
          throw new Error('इस Topic में मिलता-जुलता Question पहले से मौजूद है। Duplicate Question Save नहीं किया गया।')
        }

        const { data: lastQuestion, error: sortError } = await supabase
          .from('questions')
          .select('sort_order')
          .eq('topic_id', form.topic_id)
          .order('sort_order', { ascending: false })
          .limit(1)
          .maybeSingle()

        if (sortError) throw sortError
        nextSortOrder = Number(lastQuestion?.sort_order || 0) + 1
      }

      const { data: question, error: questionError } = await supabase
        .from('questions')
        .insert({
          subject_id: form.subject_id || null,
          topic_id: form.topic_id || null,
          question_text: form.question_hi.trim(),
          question_text_hi: form.question_hi.trim(),
          question_text_en: form.question_en.trim(),
          question_type: 'single_choice',
          question_origin: form.question_origin,
          original_exam_name: form.question_origin === 'pyq' ? form.original_exam_name.trim() : null,
          original_exam_year: form.question_origin === 'pyq' ? Number(form.original_exam_year) : null,
          marks,
          negative_marks: negativeMarks,
          sort_order: nextSortOrder,
          is_active: true,
        })
        .select('id')
        .single()

      if (questionError) throw questionError
      questionId = question.id

      if (typeof questionId !== 'string' || !questionId) {
        throw new Error('Question ID नहीं मिला। Images upload नहीं की जा सकतीं।')
      }

      const uploadedMedia = await uploadQuestionImages(questionId, imageFiles)
      // Images को Storage में रखें; Database में केवल URL/metadata जाएगा।
      uploadedImagePaths = uploadedMedia.map(item => item.path)
      if (uploadedMedia.length) {
        const { error: mediaError } = await supabase.from('questions').update({ question_media: uploadedMedia }).eq('id', questionId)
        if (mediaError) throw mediaError
      }

      // Test Builder से आया हो तो उसी Test में Mapping बनाएँ।
      if (testId) {
        const { data: lastMapping, error: mappingLoadError } = await supabase
          .from('test_questions')
          .select('sort_order')
          .eq('test_id', testId)
          .order('sort_order', { ascending: false })
          .limit(1)
          .maybeSingle()

        if (mappingLoadError) throw mappingLoadError

        const { error: mappingError } = await supabase
          .from('test_questions')
          .insert({
            test_id: testId,
            question_id: questionId,
            sort_order: Number(lastMapping?.sort_order || 0) + 1,
            marks,
            negative_marks: negativeMarks,
          })

        if (mappingError) throw mappingError
      }

      const { error: sourceError } = await supabase
        .from('question_sources')
        .insert({
          question_id: questionId,
          source_name: form.source_name.trim(),
          source_title: form.source_title.trim(),
          source_url: form.source_url.trim(),
          source_page: form.source_page.trim() || null,
        })

      if (sourceError) throw sourceError

      const optionRows = options.map((option, index) => ({
        question_id: questionId,
        option_text: option.hi.trim(),
        option_text_hi: option.hi.trim(),
        option_text_en: option.en.trim(),
        sort_order: index + 1,
      }))

      const { data: savedOptions, error: optionsError } = await supabase
        .from('question_options')
        .insert(optionRows)
        .select('id,sort_order')

      if (optionsError) throw optionsError
      if (!savedOptions || savedOptions.length !== 4) {
        throw new Error('चारों Options सही तरीके से Save नहीं हुए।')
      }

      const correctIndex = ['A', 'B', 'C', 'D'].indexOf(form.correct_option)
      const correctOption = savedOptions.find(option => option.sort_order === correctIndex + 1)
      if (!correctOption) throw new Error('Correct Answer Option नहीं मिला।')

      const { error: answerError } = await supabase
        .from('question_answers')
        .insert({ question_id: questionId, correct_option_id: correctOption.id })

      if (answerError) throw answerError

      if (form.explanation_hi.trim() || form.explanation_en.trim()) {
        const { error: explanationError } = await supabase
          .from('question_explanations')
          .insert({
            question_id: questionId,
            explanation_text: form.explanation_hi.trim() || form.explanation_en.trim(),
            explanation_text_hi: form.explanation_hi.trim() || null,
            explanation_text_en: form.explanation_en.trim() || null,
          })

        if (explanationError) throw explanationError
      }

      // यह केवल Completeness Score है; कोई Fact या Source स्वतः Verify नहीं होता।
      const score =
        15 + 20 + 20 +
        (form.explanation_hi.trim() || form.explanation_en.trim() ? 10 : 0) +
        5 + 5 + 10 + 5 + 10

      const issues: string[] = []
      if (!form.explanation_hi.trim() && !form.explanation_en.trim()) issues.push('Explanation उपलब्ध नहीं है।')

      const { error: reviewError } = await supabase
        .from('question_quality_reviews')
        .upsert({
          question_id: questionId,
          review_status: 'pending',
          quality_score: score,
          quality_issues: issues,
          source_verified: false,
          answer_verified: false,
          fact_verified: false,
          review_note: null,
          reviewed_by: null,
          reviewed_at: null,
        }, { onConflict: 'question_id' })

      if (reviewError) throw reviewError

      onSaved()
      onClose()
    } catch (err) {
      const message = err instanceof Error ? err.message : 'Question Save नहीं हुआ।'
      setError(message)

      // किसी चरण में Error आए तो Mapping सहित सभी Partial Records साफ करें।
      if (questionId) {
        // Partial failure पर Question की Storage images भी हटाएँ।
        const { data: mediaRow } = await supabase.from('questions').select('question_media').eq('id', questionId).maybeSingle()
        const mediaPaths = Array.isArray(mediaRow?.question_media) ? mediaRow.question_media.map((item: { path?: string }) => item.path).filter(Boolean) : []
        const pathsToRemove = [
          ...new Set(
            [...mediaPaths, ...uploadedImagePaths]
              .filter((path): path is string => typeof path === 'string' && path.length > 0)
          ),
        ]

        if (pathsToRemove.length) {
          const { error: storageCleanupError } = await supabase.storage
            .from('question-media')
            .remove(pathsToRemove)

          if (storageCleanupError) {
            console.error('Question image cleanup failed:', storageCleanupError)
          }
        }
        const cleanup = await Promise.all([
          supabase.from('test_questions').delete().eq('question_id', questionId),
          supabase.from('question_quality_reviews').delete().eq('question_id', questionId),
          supabase.from('question_sources').delete().eq('question_id', questionId),
          supabase.from('question_answers').delete().eq('question_id', questionId),
          supabase.from('question_explanations').delete().eq('question_id', questionId),
          supabase.from('question_options').delete().eq('question_id', questionId),
        ])

        const cleanupFailure = cleanup.find(result => result.error)
        if (!cleanupFailure) {
          const { error: deleteError } = await supabase.from('questions').delete().eq('id', questionId)
          if (deleteError) setError(previous => previous + ' | Partial Data Cleanup Error: ' + deleteError.message)
        } else {
          // Supabase का error nullable हो सकता है, इसलिए सुरक्षित fallback रखें।
          const cleanupMessage = cleanupFailure.error?.message || 'Unknown cleanup error'
          setError(previous => previous + ' | Partial Data Cleanup Error: ' + cleanupMessage)
        }
      }
    } finally {
      setSaving(false)
    }
  }

  const input = (key: keyof FormValue, label: string, required = false, type = 'text') => (
    <label style={labelStyle}>
      {label}
      <input
        style={fieldStyle}
        type={type}
        value={String(form[key])}
        required={required}
        onChange={event => updateField(key, event.target.value as FormValue[typeof key])}
        disabled={saving}
      />
    </label>
  )

  return (
    <div className="q-preview-overlay" style={{ zIndex: 1200, padding: '12px' }}>
      <div className="q-preview-modal" style={{ width: 'min(1180px, 96vw)', maxWidth: '1180px', maxHeight: '94vh', overflowY: 'auto', padding: '20px 26px' }}>
        <div className="q-preview-heading">
          <h3>+ Add Question / नया प्रश्न जोड़ें</h3>
          <button type="button" onClick={onClose} disabled={saving}><X size={19} /></button>
        </div>

        {error && <div className="q-advanced-error"><AlertCircle size={17} /> {error}</div>}
        {catalogLoading ? <p>Subject और Topic लोड हो रहे हैं...</p> : (
          <form onSubmit={handleSubmit}>
            <section style={sectionStyle}>
              <h4>Subject & Topic / विषय और टॉपिक (Optional)</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(220px,1fr))', gap: 12 }}>
                <label style={labelStyle}>Subject (Optional)
                  <select style={fieldStyle} value={form.subject_id} onChange={event => updateField('subject_id', event.target.value)} disabled={saving}>
                    <option value="">Subject चुनें (Optional)</option>
                    {subjects.map(subject => <option key={subject.id} value={subject.id}>{subject.name}</option>)}
                  </select>
                </label>
                <label style={labelStyle}>Topic (Optional)
                  <select style={fieldStyle} value={form.topic_id} onChange={event => updateField('topic_id', event.target.value)} disabled={!form.subject_id || saving}>
                    <option value="">Topic चुनें (Optional)</option>
                    {filteredTopics.map(topic => <option key={topic.id} value={topic.id}>{topic.name}</option>)}
                  </select>
                </label>
              </div>
              {!subjects.length && <p>अभी कोई Subject नहीं बना है — आप चाहें तो बिना Subject/Topic के भी प्रश्न सेव कर सकते हैं।</p>}
            </section>

            <section style={sectionStyle}>
              <h4>Question / प्रश्न</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(280px,1fr))', gap: 12 }}>
                <label style={labelStyle}>Question Hindi *
                  <textarea style={{ ...fieldStyle, minHeight: 100 }} value={form.question_hi} required onChange={event => updateField('question_hi', event.target.value)} disabled={saving} />
                </label>
                <label style={labelStyle}>Question English *
                  <textarea style={{ ...fieldStyle, minHeight: 100 }} value={form.question_en} required onChange={event => updateField('question_en', event.target.value)} disabled={saving} />
                </label>
              </div>
            </section>

            <section style={sectionStyle}>
              <h4>Question Images / प्रश्न की Images (अधिकतम 5)</h4>
              <p style={{ color: 'var(--admin-muted)', fontSize: 12 }}>JPG, PNG या WebP चुनें। Upload से पहले image WebP में compress होगी (प्रति image अधिकतम 300 KB)।</p>
              <input type="file" accept="image/jpeg,image/png,image/webp" multiple disabled={saving || imageFiles.length >= 5}
                onChange={event => {
                  const picked = Array.from(event.target.files || [])
                  setImageFiles(previous => [...previous, ...picked].slice(0, 5))
                  event.currentTarget.value = ''
                }} />
              {imageFiles.length > 0 && <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill,minmax(130px,1fr))', gap: 10, marginTop: 12 }}>
                {imageFiles.map((file, index) => <div key={`${file.name}-${index}`} style={{ border: '1px solid var(--admin-border)', borderRadius: 8, padding: 8 }}>
                  <img src={URL.createObjectURL(file)} alt={`Question image ${index + 1}`} style={{ width: '100%', height: 90, objectFit: 'contain' }} />
                  <button type="button" disabled={saving} onClick={() => setImageFiles(previous => previous.filter((_, i) => i !== index))}>Remove</button>
                </div>)}
              </div>}
              <small>{imageFiles.length}/5 selected</small>
            </section>

            <section style={sectionStyle}>
              <h4>Options / चार विकल्प</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(280px,1fr))', gap: 12 }}>
                {options.map((option, index) => (
                  <div key={index} style={{ display: 'grid', gap: 8, border: '1px solid var(--admin-border)', borderRadius: 8, padding: 12 }}>
                    <strong>Option {String.fromCharCode(65 + index)}</strong>
                    <label style={labelStyle}>Hindi *
                      <input style={fieldStyle} value={option.hi} required onChange={event => updateOption(index, 'hi', event.target.value)} disabled={saving} />
                    </label>
                    <label style={labelStyle}>English *
                      <input style={fieldStyle} value={option.en} required onChange={event => updateOption(index, 'en', event.target.value)} disabled={saving} />
                    </label>
                  </div>
                ))}
              </div>
              <label style={{ ...labelStyle, marginTop: 12 }}>Correct Answer / सही उत्तर
                <select style={fieldStyle} value={form.correct_option} onChange={event => updateField('correct_option', event.target.value)} disabled={saving}>
                  {['A', 'B', 'C', 'D'].map(value => <option key={value} value={value}>Option {value}</option>)}
                </select>
              </label>
            </section>

            <section style={sectionStyle}>
              <h4>Explanation / व्याख्या (Optional)</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(280px,1fr))', gap: 12 }}>
                <label style={labelStyle}>Hindi Explanation
                  <textarea style={{ ...fieldStyle, minHeight: 80 }} value={form.explanation_hi} onChange={event => updateField('explanation_hi', event.target.value)} disabled={saving} />
                </label>
                <label style={labelStyle}>English Explanation
                  <textarea style={{ ...fieldStyle, minHeight: 80 }} value={form.explanation_en} onChange={event => updateField('explanation_en', event.target.value)} disabled={saving} />
                </label>
              </div>
            </section>

            <section style={sectionStyle}>
              <h4>Classification / प्रश्न का स्रोत प्रकार</h4>
              <label style={labelStyle}>Question Origin
                <select style={fieldStyle} value={form.question_origin} onChange={event => updateField('question_origin', event.target.value as FormValue['question_origin'])} disabled={saving}>
                  <option value="practice">Practice Question</option>
                  <option value="pyq">Previous Year Question (PYQ)</option>
                </select>
              </label>
              {form.question_origin === 'pyq' && (
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(220px,1fr))', gap: 12, marginTop: 12 }}>
                  {input('original_exam_name', 'Original Exam Name *', true)}
                  {input('original_exam_year', 'Original Exam Year *', true, 'number')}
                </div>
              )}
            </section>

            <section style={sectionStyle}>
              <h4>Source Details / स्रोत विवरण (Admin Only)</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(220px,1fr))', gap: 12 }}>
                {input('source_name', 'Source Name *', true)}
                {input('source_title', 'Source Title *', true)}
                {input('source_url', 'Source URL *', true, 'url')}
                {input('source_page', 'Source Page / Section')}
              </div>
              <p style={{ color: 'var(--admin-muted)', fontSize: 12 }}>Source details Admin verification के लिए हैं; ये Students को नहीं दिखाए जाते।</p>
            </section>

            <section style={sectionStyle}>
              <h4>Marks / अंक</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(180px,1fr))', gap: 12 }}>
                {input('marks', 'Marks *', true, 'number')}
                {input('negative_marks', 'Negative Marks', true, 'number')}
              </div>
            </section>

            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 10, paddingBottom: 8 }}>
              <button type="button" className="q-advanced-btn" onClick={onClose} disabled={saving}>Cancel</button>
              <button type="submit" className="q-advanced-btn q-import-btn" disabled={saving || catalogLoading}>
                <Save size={16} /> {saving ? 'Saving...' : 'Save Question'}
              </button>
            </div>
          </form>
        )}
      </div>
    </div>
  )
}