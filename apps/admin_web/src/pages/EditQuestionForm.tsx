import { useEffect, useMemo, useState } from 'react'
import { AlertCircle, Save, X } from 'lucide-react'
import { supabase } from '../lib/supabase'
import {
  normalizeQuestionMedia,
  uploadQuestionImages,
  type QuestionMediaItem,
} from './questionMedia'

type OptionValue = { id?: string; hi: string; en: string }
type FormValue = {
  subject_id: string; topic_id: string
  question_hi: string; question_en: string
  explanation_hi: string; explanation_en: string
  question_origin: 'practice' | 'pyq'; original_exam_name: string; original_exam_year: string
  source_name: string; source_title: string; source_url: string; source_page: string
  marks: string; negative_marks: string; correct_option: string
}
type Props = { questionId: string; onClose: () => void; onSaved: () => void; onNext?: () => void }

const fieldStyle = { width: '100%', boxSizing: 'border-box' as const, padding: '10px 12px', border: '1px solid var(--admin-input-border)', borderRadius: '8px', fontSize: '14px', background: 'var(--admin-surface-raised)', color: 'var(--admin-text)' }
const labelStyle = { display: 'grid', gap: '6px', fontSize: '13px', fontWeight: 600, color: 'var(--admin-label)' }
const sectionStyle = { border: '1px solid var(--admin-border)', borderRadius: '10px', padding: '16px', marginBottom: '14px' }

export default function EditQuestionForm({ questionId, onClose, onSaved, onNext }: Props) {
  const [form, setForm] = useState<FormValue>({
    subject_id: '', topic_id: '', question_hi: '', question_en: '',
    explanation_hi: '', explanation_en: '', question_origin: 'practice',
    original_exam_name: '', original_exam_year: '', source_name: '', source_title: '',
    source_url: '', source_page: '', marks: '1', negative_marks: '0', correct_option: 'A',
  })
  const [options, setOptions] = useState<OptionValue[]>([
    { hi: '', en: '' }, { hi: '', en: '' }, { hi: '', en: '' }, { hi: '', en: '' },
  ])
  const [subjects, setSubjects] = useState<{ id: string; name: string }[]>([])
  const [topics, setTopics] = useState<{ id: string; subject_id: string; name: string }[]>([])
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [verification, setVerification] = useState({ source: false, answer: false, fact: false })
  const [originalContentSnapshot, setOriginalContentSnapshot] = useState('')
  const [questionMedia, setQuestionMedia] = useState<QuestionMediaItem[]>([])
  const [newImageFiles, setNewImageFiles] = useState<File[]>([])
  const [originalQuestionMedia, setOriginalQuestionMedia] =
    useState<QuestionMediaItem[]>([])
  const allVerified = verification.source && verification.answer && verification.fact
  const filteredTopics = useMemo(() => topics.filter(item => item.subject_id === form.subject_id), [topics, form.subject_id])

  useEffect(() => {
    let active = true
    async function load() {
      setLoading(true)
      setError('')
      try {
        const [subjectsResult, topicsResult, questionResult, optionsResult, answerResult, explanationResult, sourceResult, reviewResult] = await Promise.all([
          supabase.from('subjects').select('id,name').order('sort_order'),
          supabase.from('topics').select('id,subject_id,name').order('sort_order'),
          supabase.from('questions').select('id,subject_id,topic_id,question_text_hi,question_text_en,question_text,question_origin,original_exam_name,original_exam_year,marks,negative_marks,question_media,question_image_url').eq('id', questionId).single(),
          supabase.from('question_options').select('id,option_text,option_text_hi,option_text_en,sort_order').eq('question_id', questionId).order('sort_order'),
          supabase.from('question_answers').select('correct_option_id').eq('question_id', questionId).limit(1),
          supabase.from('question_explanations').select('explanation_text,explanation_text_hi,explanation_text_en').eq('question_id', questionId).limit(1),
          supabase.from('question_sources').select('source_name,source_title,source_url,source_page').eq('question_id', questionId).limit(1),
          supabase.from('question_quality_reviews').select('review_status,source_verified,answer_verified,fact_verified').eq('question_id', questionId).maybeSingle(),
        ])
        const failure = [subjectsResult, topicsResult, questionResult, optionsResult, answerResult, explanationResult, sourceResult, reviewResult].find(result => result.error)
        if (failure?.error) throw failure.error
        if (!active) return
        const q = questionResult.data
        if (!q) {
          throw new Error('यह Question उपलब्ध नहीं है या Delete हो चुका है।')
        }

        setQuestionMedia(
          normalizeQuestionMedia(q.question_media, q.question_image_url)
        )
        setOriginalQuestionMedia(
          normalizeQuestionMedia(q.question_media, q.question_image_url)
        )
        setNewImageFiles([])
        // .single() के बावजूद TypeScript Data को null मान सकता है; आगे बढ़ने से पहले जाँचें।
        const source = sourceResult.data?.[0]
        const explanation = explanationResult.data?.[0]
        const review = reviewResult.data
        setVerification({ source: Boolean(review?.source_verified), answer: Boolean(review?.answer_verified), fact: Boolean(review?.fact_verified) })
        const optionRows = optionsResult.data || []
        if (optionRows.length !== 4) throw new Error('इस Question के चार Options उपलब्ध नहीं हैं। पहले Data ठीक करें।')
        const correctId = answerResult.data?.[0]?.correct_option_id
        const correctIndex = optionRows.findIndex(option => option.id === correctId)
        setSubjects(subjectsResult.data || [])
        setTopics(topicsResult.data || [])
        const loadedForm: FormValue = {
          subject_id: q.subject_id || '', topic_id: q.topic_id || '',
          question_hi: q.question_text_hi || q.question_text || '', question_en: q.question_text_en || '',
          explanation_hi: explanation?.explanation_text_hi || explanation?.explanation_text || '',
          explanation_en: explanation?.explanation_text_en || '',
          question_origin: q.question_origin === 'pyq' ? 'pyq' : 'practice',
          original_exam_name: q.original_exam_name || '', original_exam_year: q.original_exam_year ? String(q.original_exam_year) : '',
          source_name: source?.source_name || '', source_title: source?.source_title || '',
          source_url: source?.source_url || '', source_page: source?.source_page || '',
          marks: String(q.marks ?? 1), negative_marks: String(q.negative_marks ?? 0),
          correct_option: ['A', 'B', 'C', 'D'][correctIndex] || 'A',
        }
        const loadedOptions = optionRows.map(option => ({
          id: option.id, hi: option.option_text_hi || option.option_text || '', en: option.option_text_en || '',
        }))
        setForm(loadedForm)
        setOptions(loadedOptions)
        setOriginalContentSnapshot(JSON.stringify({ form: loadedForm, options: loadedOptions }))
      } catch (err) {
        if (active) setError(err instanceof Error ? err.message : 'Question Data लोड नहीं हुआ।')
      } finally {
        if (active) setLoading(false)
      }
    }
    void load()
    return () => { active = false }
  }, [questionId])

  function updateField<K extends keyof FormValue>(key: K, value: FormValue[K]) {
    setForm(previous => ({ ...previous, [key]: value, ...(key === 'subject_id' ? { topic_id: '' } : {}) }))
    // Content बदलते ही पुरानी Verification हटाएँ; Admin दोबारा Select All कर सकता है।
    setVerification({ source: false, answer: false, fact: false })
  }
  function updateOption(index: number, key: 'hi' | 'en', value: string) {
    setOptions(previous => previous.map((item, i) => i === index ? { ...item, [key]: value } : item))
    setVerification({ source: false, answer: false, fact: false })
  }

  async function handleSubmit(event: React.FormEvent<HTMLFormElement>) {
    const submitter = (event.nativeEvent as SubmitEvent).submitter as HTMLButtonElement | null
    const shouldGoNext = submitter?.value === 'save-next'
    event.preventDefault()
    if (saving) return
    setError('')
    if (!form.question_hi.trim() || !form.question_en.trim()) return setError('Question Hindi और English दोनों में भरें।')
    if (options.length !== 4 || options.some(item => !item.hi.trim() || !item.en.trim())) return setError('चारों Options Hindi और English दोनों में भरें।')
    if (form.question_origin === 'pyq' && (!form.original_exam_name.trim() || !/^\d{4}$/.test(form.original_exam_year) || Number(form.original_exam_year) < 1950 || Number(form.original_exam_year) > new Date().getFullYear())) return setError('PYQ के लिए सही Exam Name और Year भरें।')
    const marks = Number(form.marks)
    const negativeMarks = Number(form.negative_marks)
    if (!Number.isFinite(marks) || marks <= 0 || !Number.isFinite(negativeMarks) || negativeMarks < 0 || negativeMarks > marks) return setError('Marks शून्य से अधिक और Negative Marks, Marks से अधिक नहीं होने चाहिए।')
    try {
      const url = new URL(form.source_url.trim())
      if (!['http:', 'https:'].includes(url.protocol)) throw new Error()
    } catch { return setError('Valid HTTP/HTTPS Source URL भरें।') }
    if (!form.source_name.trim() || !form.source_title.trim()) return setError('Source Name और Source Title जरूरी हैं।')
    const contentChanged = originalContentSnapshot !== JSON.stringify({ form, options })
    // तीनों Verification checkbox चुने होने पर ही Question Approved होगा।

    setSaving(true)
    try {
      // यदि Topic चुना गया हो तो उसी Topic में अपने Question को छोड़कर Duplicate Question रोकें।
      if (form.topic_id) {
        const { data: existing, error: duplicateError } = await supabase.from('questions')
          .select('id,question_text_hi,question_text_en').eq('topic_id', form.topic_id).neq('id', questionId)
        if (duplicateError) throw duplicateError
        const normalize = (value: string) => value.toLowerCase().replace(/\s+/g, ' ').replace(/[^\p{L}\p{N} ]/gu, '').trim()
        const hi = normalize(form.question_hi), en = normalize(form.question_en)
        if ((existing || []).some(item => (item.question_text_hi && normalize(item.question_text_hi) === hi) || (item.question_text_en && normalize(item.question_text_en) === en))) {
          throw new Error('इस Topic में मिलता-जुलता Question पहले से मौजूद है।')
        }
      }

      // नई Images को Storage में Upload करें।
      let uploadedMedia: QuestionMediaItem[] = []

      if (newImageFiles.length > 0) {
        uploadedMedia = await uploadQuestionImages(
          questionId,
          newImageFiles,
          questionMedia.length,
        )
      }

      const finalMedia = [...questionMedia, ...uploadedMedia]

      if (finalMedia.length > 5) {
        throw new Error('एक Question में अधिकतम 5 Images रख सकते हैं।')
      }

      // Main Question Update करें; उसी Question ID से Test Mappings सुरक्षित रहेंगी।
      const { error: questionError } = await supabase.from('questions').update({
        subject_id: form.subject_id || null, topic_id: form.topic_id || null,
        question_text: form.question_hi.trim(), question_text_hi: form.question_hi.trim(),
        question_text_en: form.question_en.trim(), question_type: 'single_choice',
        question_origin: form.question_origin,
        original_exam_name: form.question_origin === 'pyq' ? form.original_exam_name.trim() : null,
        original_exam_year: form.question_origin === 'pyq' ? Number(form.original_exam_year) : null,
        marks, negative_marks: negativeMarks, updated_at: new Date().toISOString(),
      }).eq('id', questionId)
      if (questionError) throw questionError

      // सभी जुड़े Tests में Marks एक समान रखें, क्योंकि Grading Mapping से होती है।
      const { error: questionMediaError } = await supabase
        .from('questions')
        .update({
          question_media: finalMedia,
          question_image_url: finalMedia[0]?.url || null,
        })
        .eq('id', questionId)

      if (questionMediaError) throw questionMediaError

      const { error: mappingError } = await supabase
        .from('test_questions')
        .update({
          marks,
          negative_marks: negativeMarks,
        })
        .eq('question_id', questionId)

      if (mappingError) throw mappingError

  // apps/admin_web/src/pages/EditQuestionForm.tsx (handleSubmit के अंदर)

  // पुराने Options के UUIDs सुरक्षित रखते हुए UPDATE करें ताकि पुराने attempt_answers में selected_option_id NULL न हो
  const updatedOptionIds: { id: string; sort_order: number }[] = []

  for (let index = 0; index < options.length; index++) {
    const option = options[index]
    const payload = {
      question_id: questionId,
      option_text: option.hi.trim(),
      option_text_hi: option.hi.trim(),
      option_text_en: option.en.trim(),
      sort_order: index + 1,
    }

    if (option.id) {
      const { data: updatedOpt, error: optUpdateErr } = await supabase
        .from('question_options')
        .update(payload)
        .eq('id', option.id)
        .eq('question_id', questionId)
        .select('id, sort_order')
        .single()
      if (optUpdateErr) throw optUpdateErr
      updatedOptionIds.push(updatedOpt)
    } else {
      const { data: insertedOpt, error: optInsertErr } = await supabase
        .from('question_options')
        .insert(payload)
        .select('id, sort_order')
        .single()
      if (optInsertErr) throw optInsertErr
      updatedOptionIds.push(insertedOpt)
    }
  }

  const correctIndex = ['A', 'B', 'C', 'D'].indexOf(form.correct_option)
  const correctOption = updatedOptionIds.find(item => item.sort_order === correctIndex + 1)
  if (!correctOption) throw new Error('Correct Answer Option Save नहीं हुआ।')

  const { error: answerUpsertError } = await supabase
    .from('question_answers')
    .upsert(
      { question_id: questionId, correct_option_id: correctOption.id },
      { onConflict: 'question_id' },
    )
  if (answerUpsertError) throw answerUpsertError

      // Source Metadata Admin-only Table में Update करें।
      const { error: sourceError } = await supabase.from('question_sources').upsert({
        question_id: questionId, source_name: form.source_name.trim(),
        source_title: form.source_title.trim(), source_url: form.source_url.trim(),
        source_page: form.source_page.trim() || null,
      }, { onConflict: 'question_id' })
      if (sourceError) throw sourceError

      // पहले verification flags को Pending status में अलग से persist करें।
      // Database trigger जानबूझकर उसी UPDATE में flags + approved status स्वीकार नहीं करता।
      const isApproved = allVerified
      const { data: authData, error: authError } = await supabase.auth.getUser()
      if (authError) throw authError
      if (isApproved && !authData.user) {
        throw new Error('Approval के लिए Admin Session उपलब्ध नहीं है। दोबारा Login करें।')
      }

      const reviewNow = new Date().toISOString()
      const reviewPayload = {
        question_id: questionId,
        review_status: 'pending' as const,
        quality_score: (!form.explanation_hi.trim() && !form.explanation_en.trim()) ? 90 : 100,
        quality_issues: (!form.explanation_hi.trim() && !form.explanation_en.trim()) ? ['Explanation उपलब्ध नहीं है।'] : [],
        review_note: isApproved
          ? 'Verification flags saved from Edit Question; approval follows in a separate update.'
          : 'Saved from Edit Question; pending review.',
        reviewed_by: null,
        reviewed_at: null,
        source_verified: verification.source,
        answer_verified: verification.answer,
        fact_verified: verification.fact,
        updated_at: reviewNow,
      }

      const { error: reviewSaveError } = await supabase
        .from('question_quality_reviews')
        .upsert(reviewPayload, { onConflict: 'question_id' })
      if (reviewSaveError) throw reviewSaveError

      // अब पुराने row में तीनों flags पहले से TRUE हैं; अलग UPDATE approval trigger पास करेगा।
      if (isApproved) {
        const { error: approveError } = await supabase
          .from('question_quality_reviews')
          .update({
            review_status: 'approved',
            review_note: 'Approved from Edit Question after all verifications were saved.',
            reviewed_by: authData.user!.id,
            reviewed_at: new Date().toISOString(),
            updated_at: new Date().toISOString(),
          })
          .eq('question_id', questionId)
        if (approveError) throw approveError
      }

      // केवल वास्तविक Question Content बदलने पर जुड़े Published Tests को Draft करें।
      if (contentChanged) {
        const { data: linkedTests, error: linkedTestsError } = await supabase
          .from('test_questions')
          .select('test_id')
          .eq('question_id', questionId)
        if (linkedTestsError) throw linkedTestsError

        const linkedTestIds = [...new Set((linkedTests || []).map(row => row.test_id))]
        if (linkedTestIds.length > 0) {
          const { error: unpublishError } = await supabase
            .from('tests')
            .update({ is_published: false })
            .in('id', linkedTestIds)
            .eq('is_published', true)
          if (unpublishError) throw unpublishError
        }
      }

      const retainedPaths = new Set(
        finalMedia.map(item => item.path).filter(Boolean)
      )

      const removedPaths = originalQuestionMedia
        .filter(item => item.path && !retainedPaths.has(item.path))
        .map(item => item.path)

      if (removedPaths.length > 0) {
        const { error: removeError } = await supabase.storage
          .from('question-media')
          .remove(removedPaths)

        if (removeError) {
          console.error('Old question images cleanup failed:', removeError.message)
        }
      }

      onSaved()
      if (shouldGoNext && onNext) {
        onNext()
      } else {
        onClose()
      }
    } catch (err: unknown) {
      // Supabase/PostgREST errors हमेशा Error instance नहीं होते।
      // असली message, details और hint दिखाएँ ताकि Update failure diagnose हो सके।
      console.error('Question Update failed:', err)

      const errorRecord =
        typeof err === 'object' && err !== null
          ? (err as Record<string, unknown>)
          : null

      const errorMessage =
        err instanceof Error
          ? err.message
          : typeof errorRecord?.message === 'string'
            ? errorRecord.message
            : typeof errorRecord?.details === 'string'
              ? errorRecord.details
              : typeof err === 'string'
                ? err
                : 'Question Update नहीं हुआ। Browser Console में पूरा error देखें।'

      const errorDetails =
        errorRecord && typeof errorRecord.details === 'string'
          ? ` Details: ${errorRecord.details}`
          : ''
      const errorHint =
        errorRecord && typeof errorRecord.hint === 'string'
          ? ` Hint: ${errorRecord.hint}`
          : ''
      const errorCode =
        errorRecord && typeof errorRecord.code === 'string'
          ? ` (Code: ${errorRecord.code})`
          : ''

      setError(`${errorMessage}${errorCode}${errorDetails}${errorHint}`)
    } finally {
      setSaving(false)
    }
  }

  const input = (key: keyof FormValue, label: string, required = false, type = 'text') => (
    <label style={labelStyle}>{label}
      <input style={fieldStyle} type={type} step={type === 'number' ? 'any' : undefined} value={String(form[key])} required={required}
        onChange={event => updateField(key, event.target.value as FormValue[typeof key])} disabled={saving} />
    </label>
  )

  return (
    <div className="q-preview-overlay" style={{ zIndex: 1300, padding: '12px' }}>
      <div
        className="q-preview-modal"
        style={{
          width: 'min(1180px, 96vw)',
          maxWidth: '1180px',
          maxHeight: '94vh',
          overflowY: 'auto',
          padding: '20px 26px',
        }}
      >
        <div
          className="q-preview-heading"
          style={{
            position: 'sticky',
            top: -20,
            zIndex: 5,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            background: 'var(--admin-surface, var(--tk-surface-soft, #fff))',
            padding: '12px 0',
            marginTop: -12,
            marginBottom: 16,
            borderBottom: '1px solid var(--admin-border)',
          }}
        >
          <h3 style={{ fontSize: '18px' }}>Edit Existing Question / प्रश्न Edit करें</h3>
          <button type="button" onClick={onClose} disabled={saving} aria-label="Close">
            <X size={20} />
          </button>
        </div>
        {error && <div className="q-advanced-error"><AlertCircle size={17} /> {error}</div>}
        {loading ? <p>Question Data लोड हो रहा है...</p> : (
          <form onSubmit={handleSubmit}>
            <section style={sectionStyle}><h4>Subject & Topic / विषय और टॉपिक (Optional)</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(260px,1fr))', gap: 14 }}>
                <label style={labelStyle}>Subject (Optional)
                  <select style={fieldStyle} value={form.subject_id} onChange={event => updateField('subject_id', event.target.value)} disabled={saving}>
                    <option value="">Subject चुनें (Optional)</option>{subjects.map(item => <option key={item.id} value={item.id}>{item.name}</option>)}
                  </select>
                </label>
                <label style={labelStyle}>Topic (Optional)
                  <select style={fieldStyle} value={form.topic_id} onChange={event => updateField('topic_id', event.target.value)} disabled={saving || !form.subject_id}>
                    <option value="">Topic चुनें (Optional)</option>{filteredTopics.map(item => <option key={item.id} value={item.id}>{item.name}</option>)}
                  </select>
                </label>
              </div>
            </section>
            <section style={sectionStyle}><h4>Question / प्रश्न</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(380px,1fr))', gap: 14 }}>
                <label style={labelStyle}>Question Hindi *
                  <textarea style={{ ...fieldStyle, minHeight: 135, lineHeight: 1.55, resize: 'vertical' }} value={form.question_hi} required onChange={event => updateField('question_hi', event.target.value)} disabled={saving} />
                </label>
                <label style={labelStyle}>Question English *
                  <textarea style={{ ...fieldStyle, minHeight: 135, lineHeight: 1.55, resize: 'vertical' }} value={form.question_en} required onChange={event => updateField('question_en', event.target.value)} disabled={saving} />
                </label>
              </div>
            </section>

            <section style={sectionStyle}>
            <h4>Question Images / प्रश्न की Images (अधिकतम 5)</h4>

            <input
              type="file"
              accept="image/jpeg,image/png,image/webp"
              multiple
              disabled={saving}
              onChange={event => {
                const files = Array.from(event.target.files || [])
                const remaining = 5 - questionMedia.length - newImageFiles.length

                if (files.length > remaining) {
                  setError(`अधिकतम 5 Images रख सकते हैं। अभी ${remaining} और जोड़ सकते हैं।`)
                  event.target.value = ''
                  return
                }

                setNewImageFiles(previous => [...previous, ...files].slice(0, remaining))
                setError('')
                event.target.value = ''
              }}
            />

            <div style={{
              display: 'grid',
              gridTemplateColumns: 'repeat(auto-fit,minmax(130px,1fr))',
              gap: 12,
              marginTop: 14,
            }}>
              {questionMedia.map((item, index) => (
                <div key={item.path || item.url} style={{
                  border: '1px solid var(--admin-border)',
                  borderRadius: 8,
                  padding: 8,
                }}>
                  <img
                    src={item.url}
                    alt={`Question image ${index + 1}`}
                    style={{ width: '100%', height: 110, objectFit: 'contain' }}
                  />
                  <button
                    type="button"
                    disabled={saving}
                    onClick={() => setQuestionMedia(previous =>
                      previous.filter((_, i) => i !== index)
                    )}
                  >
                    Remove
                  </button>
                </div>
              ))}

              {newImageFiles.map((file, index) => (
                <div key={`${file.name}-${index}`} style={{
                  border: '1px solid var(--admin-border)',
                  borderRadius: 8,
                  padding: 8,
                }}>
                  <img
                    src={URL.createObjectURL(file)}
                    alt={file.name}
                    style={{ width: '100%', height: 110, objectFit: 'contain' }}
                  />
                  <button
                    type="button"
                    disabled={saving}
                    onClick={() => setNewImageFiles(previous =>
                      previous.filter((_, i) => i !== index)
                    )}
                  >
                    Remove
                  </button>
                </div>
              ))}
            </div>

            <p style={{ color: 'var(--admin-muted)', fontSize: 12 }}>
              JPG, PNG और WebP स्वीकार हैं। प्रत्येक Image अधिकतम 300 KB तक compress होगी।
            </p>
          </section>
            <section style={sectionStyle}><h4>Options / चार विकल्प और सही उत्तर</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(380px,1fr))', gap: 14 }}>
                {options.map((item, index) => <div key={index} style={{ display: 'grid', gap: 10, border: '1px solid var(--admin-border)', borderRadius: 10, padding: 14 }}>
                  <strong style={{ fontSize: 14 }}>Option {String.fromCharCode(65 + index)}</strong>
                  <label style={labelStyle}>Hindi *<input style={fieldStyle} value={item.hi} required onChange={event => updateOption(index, 'hi', event.target.value)} disabled={saving} /></label>
                  <label style={labelStyle}>English *<input style={fieldStyle} value={item.en} required onChange={event => updateOption(index, 'en', event.target.value)} disabled={saving} /></label>
                </div>)}
              </div>
              <label style={{ ...labelStyle, marginTop: 14, maxWidth: 320 }}>Correct Answer
                <select style={fieldStyle} value={form.correct_option} onChange={event => updateField('correct_option', event.target.value)} disabled={saving}>
                  {['A', 'B', 'C', 'D'].map(value => <option key={value} value={value}>Option {value}</option>)}
                </select>
              </label>
            </section>
            <section style={sectionStyle}><h4>Explanation / व्याख्या (Optional)</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(380px,1fr))', gap: 14 }}>
                <label style={labelStyle}>Hindi
                  <textarea style={{ ...fieldStyle, minHeight: 110, lineHeight: 1.55, resize: 'vertical' }} value={form.explanation_hi} onChange={event => updateField('explanation_hi', event.target.value)} disabled={saving} />
                </label>
                <label style={labelStyle}>English
                  <textarea style={{ ...fieldStyle, minHeight: 110, lineHeight: 1.55, resize: 'vertical' }} value={form.explanation_en} onChange={event => updateField('explanation_en', event.target.value)} disabled={saving} />
                </label>
              </div>
            </section>
            <section style={sectionStyle}><h4>Classification / प्रश्न का प्रकार</h4>
              <label style={{ ...labelStyle, maxWidth: 360 }}>Question Origin
                <select style={fieldStyle} value={form.question_origin} onChange={event => updateField('question_origin', event.target.value as FormValue['question_origin'])} disabled={saving}>
                  <option value="practice">Practice Question</option><option value="pyq">Previous Year Question (PYQ)</option>
                </select>
              </label>
              {form.question_origin === 'pyq' && <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(260px,1fr))', gap: 14, marginTop: 12 }}>
                {input('original_exam_name', 'Original Exam Name *', true)}{input('original_exam_year', 'Original Exam Year *', true, 'number')}
              </div>}
            </section>
            <section style={sectionStyle}><h4>Source Details / स्रोत विवरण (Admin Only)</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(240px,1fr))', gap: 14 }}>
                {input('source_name', 'Source Name *', true)}{input('source_title', 'Source Title *', true)}
                {input('source_url', 'Source URL *', true, 'url')}{input('source_page', 'Source Page / Section')}
              </div>
              <p style={{ color: 'var(--admin-muted)', fontSize: 12, marginTop: 8 }}>Source details केवल Admin verification के लिए हैं; Students को नहीं दिखाए जाते।</p>
            </section>
            <section style={sectionStyle}><h4>Marks / अंक</h4>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(220px,1fr))', gap: 14, maxWidth: 520 }}>
                {input('marks', 'Marks *', true, 'number')}{input('negative_marks', 'Negative Marks', true, 'number')}
              </div>
            </section>
            <section style={sectionStyle}>
              <h4>Quality Verification & Approval / गुणवत्ता जाँच और अनुमोदन</h4>
              <label style={{ display: 'flex', alignItems: 'center', gap: 9, marginBottom: 12, fontWeight: 700, fontSize: 13, color: 'var(--admin-text)' }}>
                <input type="checkbox" checked={allVerified}
                  ref={element => { if (element) element.indeterminate = !allVerified && Object.values(verification).some(Boolean) }}
                  onChange={event => setVerification({ source: event.target.checked, answer: event.target.checked, fact: event.target.checked })}
                  disabled={saving} />
                Select All Verification Checkboxes
              </label>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit,minmax(210px,1fr))', gap: 10 }}>
                <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13, color: 'var(--admin-text)' }}>
                  <input type="checkbox" checked={verification.source} onChange={event => setVerification(old => ({ ...old, source: event.target.checked }))} disabled={saving} />
                  Source Verified / स्रोत सत्यापित
                </label>
                <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13, color: 'var(--admin-text)' }}>
                  <input type="checkbox" checked={verification.answer} onChange={event => setVerification(old => ({ ...old, answer: event.target.checked }))} disabled={saving} />
                  Answer Verified / उत्तर सत्यापित
                </label>
                <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: 13, color: 'var(--admin-text)' }}>
                  <input type="checkbox" checked={verification.fact} onChange={event => setVerification(old => ({ ...old, fact: event.target.checked }))} disabled={saving} />
                  Fact Verified / तथ्य सत्यापित
                </label>
              </div>
              <p style={{ color: 'var(--admin-muted)', fontSize: 12, margin: '10px 0 0' }}>
                Select All Verification Checkboxes चुनने पर तीनों Verification एक साथ सेव होंगे और Question Approved हो जाएगा।
              </p>
            </section>
            <div className="q-quality-disclaimer">Question Content बदलने पर पुरानी Verification हटेगी। तीनों Verification दोबारा चुनकर Save करने पर Question Approved होगा।</div>
            <div
              style={{
                position: 'sticky',
                bottom: -20,
                zIndex: 5,
                display: 'flex',
                justifyContent: 'flex-end',
                gap: 10,
                padding: '12px 0',
                marginTop: 12,
                background: 'var(--admin-surface, var(--tk-surface-soft, #fff))',
                borderTop: '1px solid var(--admin-border)',
              }}
            >
              <button type="button" className="q-advanced-btn" onClick={onClose} disabled={saving}>Cancel</button>
              <button
                type="submit"
                name="edit-action"
                value="save"
                className="q-advanced-btn"
                disabled={saving}
              >
                <Save size={16} /> {saving ? 'Saving...' : 'Update Question'}
              </button>
              <button
                type="submit"
                name="edit-action"
                value="save-next"
                className="q-advanced-btn q-import-btn"
                disabled={saving || !onNext}
                title="वर्तमान Question Save करके Filter में अगला Question खोलें"
              >
                <Save size={16} /> {saving ? 'Saving...' : 'Save & Next'}
              </button>
            </div>
          </form>
        )}
      </div>
    </div>
  )
}