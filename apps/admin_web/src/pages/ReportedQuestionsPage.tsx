import { useCallback, useEffect, useState } from 'react'
import { supabase } from '../lib/supabase'
import EditQuestionForm from './EditQuestionForm'
import './question-bank/questionBank.css'

type Report = { id: string; question_id: string; reason: string; note: string | null; created_at: string; text: string }

export default function ReportedQuestionsPage() {
  const [reports, setReports] = useState<Report[]>([])
  const [message, setMessage] = useState('Loading…')
  const [editing, setEditing] = useState<Report | null>(null)

  const load = useCallback(async () => {
    const { data, error } = await supabase
      .from('question_reports')
      .select('id,question_id,reason,note,created_at')
      .eq('status', 'open')
      .order('created_at')
      .limit(100)
    if (error) return setMessage(error.message)
    if (!data.length) {
      setReports([])
      setMessage('कोई खुली report नहीं है।')
      return
    }
    const ids = [...new Set(data.map((r) => r.question_id))]
    const questions = await supabase.from('questions').select('id,question_text,question_text_hi').in('id', ids)
    if (questions.error) return setMessage(questions.error.message)
    const texts = new Map(questions.data.map((q) => [q.id, q.question_text_hi || q.question_text]))
    setReports(data.map((r) => ({ ...r, text: texts.get(r.question_id) ?? 'Question उपलब्ध नहीं' })))
    setMessage('')
  }, [])

  useEffect(() => {
    let active = true
    Promise.resolve().then(() => {
      if (active) void load()
    })
    return () => {
      active = false
    }
  }, [load])

  async function close(id: string, status: 'resolved' | 'dismissed') {
    const { error } = await supabase.from('question_reports').update({ status }).eq('id', id)
    if (error) return setMessage(error.message)
    await load()
  }

  return (
    <section>
      <h2>Reported Questions</h2>
      {message && <p>{message}</p>}
      {editing && (
        <EditQuestionForm
          key={editing.question_id}
          questionId={editing.question_id}
          keepPublished
          onClose={() => setEditing(null)}
          onSaved={() => void close(editing.id, 'resolved')}
        />
      )}
      {reports.map((r) => (
        <article key={r.id} style={{ border: '1px solid #8884', borderRadius: 12, padding: 16, marginBottom: 12 }}>
          <p><strong>{r.text}</strong></p>
          <p>{r.reason}{r.note ? `: ${r.note}` : ''}</p>
          <small>ID: {r.question_id} · {new Date(r.created_at).toLocaleDateString('hi-IN')}</small>
          <div style={{ display: 'flex', gap: 8, marginTop: 8 }}>
            <button type="button" onClick={() => setEditing(r)}>Edit Question</button>
            <button type="button" onClick={() => close(r.id, 'resolved')}>Resolved</button>
            <button type="button" onClick={() => close(r.id, 'dismissed')}>Dismiss</button>
          </div>
        </article>
      ))}
    </section>
  )
}
