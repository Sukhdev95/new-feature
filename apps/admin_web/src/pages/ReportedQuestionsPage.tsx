import { useCallback, useEffect, useState } from 'react'
import { supabase } from '../lib/supabase'
import EditQuestionForm from './EditQuestionForm'
import './question-bank/questionBank.css'

type ReportStatus = 'open' | 'resolved' | 'dismissed'
type Report = {
  id: string
  question_id: string
  reason: string
  note: string | null
  status: ReportStatus
  created_at: string
  text: string
}

type ReportedQuestionsPageProps = {
  onUpdated?: () => void
}

export default function ReportedQuestionsPage({ onUpdated }: ReportedQuestionsPageProps) {
  const [reports, setReports] = useState<Report[]>([])
  const [filter, setFilter] = useState<ReportStatus>('open')
  const [message, setMessage] = useState('Loading…')
  const [editing, setEditing] = useState<Report | null>(null)
  const [updatingId, setUpdatingId] = useState<string | null>(null)

  const load = useCallback(async () => {
    setMessage('Loading…')
    const { data, error } = await supabase
      .from('question_reports')
      .select('id,question_id,reason,note,status,created_at')
      .eq('status', filter)
      .order('created_at', { ascending: filter === 'open' })
      .limit(100)
    if (error) return setMessage(error.message)
    if (!data.length) {
      setReports([])
      setMessage(
        filter === 'open'
          ? 'कोई खुली report नहीं है।'
          : filter === 'resolved'
            ? 'कोई resolved report नहीं मिली।'
            : 'कोई dismissed report नहीं मिली।',
      )
      return
    }
    const ids = [...new Set(data.map((r) => r.question_id))]
    const questions = await supabase.from('questions').select('id,question_text,question_text_hi').in('id', ids)
    if (questions.error) return setMessage(questions.error.message)
    const texts = new Map(questions.data.map((q) => [q.id, q.question_text_hi || q.question_text]))
    setReports(
      data.map((r) => ({
        ...r,
        status: r.status as ReportStatus,
        text: texts.get(r.question_id) ?? 'Question उपलब्ध नहीं',
      })),
    )
    setMessage('')
  }, [filter])

  useEffect(() => {
    let active = true
    Promise.resolve().then(() => {
      if (active) void load()
    })
    return () => {
      active = false
    }
  }, [load])

  async function updateStatus(id: string, status: ReportStatus) {
    setUpdatingId(id)
    const { error } = await supabase.from('question_reports').update({ status }).eq('id', id)
    setUpdatingId(null)
    if (error) return setMessage(error.message)
    await load()
    onUpdated?.()
  }

  const filterButtons: { id: ReportStatus; label: string }[] = [
    { id: 'open', label: 'Open' },
    { id: 'resolved', label: 'Resolved' },
    { id: 'dismissed', label: 'Dismissed' },
  ]

  return (
    <section>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 10, marginBottom: 14 }}>
        <h2 style={{ margin: 0 }}>Reported Questions</h2>
        <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
          {filterButtons.map((btn) => (
            <button
              key={btn.id}
              type="button"
              onClick={() => setFilter(btn.id)}
              style={{
                padding: '6px 12px',
                borderRadius: 999,
                border: filter === btn.id ? '1px solid var(--tk-primary)' : '1px solid var(--admin-input-border)',
                background: filter === btn.id ? 'var(--tk-primary)' : 'var(--admin-surface)',
                color: filter === btn.id ? '#fff' : 'var(--admin-text)',
                fontSize: 12,
                fontWeight: 700,
                cursor: 'pointer',
              }}
            >
              {btn.label}
            </button>
          ))}
        </div>
      </div>

      {message && <p>{message}</p>}
      {editing && (
        <EditQuestionForm
          key={editing.question_id}
          questionId={editing.question_id}
          keepPublished
          onClose={() => setEditing(null)}
          onSaved={() => void updateStatus(editing.id, 'resolved')}
        />
      )}
      {reports.map((r) => (
        <article key={r.id} style={{ border: '1px solid #8884', borderRadius: 12, padding: 14, marginBottom: 10 }}>
          <p style={{ margin: '0 0 6px' }}><strong>{r.text}</strong></p>
          <p style={{ margin: '0 0 6px', fontSize: 13 }}>{r.reason}{r.note ? `: ${r.note}` : ''}</p>
          <small style={{ color: 'var(--admin-muted)' }}>
            ID: {r.question_id.slice(0, 8)}... · {new Date(r.created_at).toLocaleDateString('hi-IN')}
          </small>
          <div style={{ display: 'flex', gap: 8, marginTop: 10, flexWrap: 'wrap' }}>
            <button type="button" onClick={() => setEditing(r)}>Edit Question</button>
            {r.status === 'open' ? (
              <>
                <button type="button" disabled={updatingId === r.id} onClick={() => void updateStatus(r.id, 'resolved')}>
                  Resolved
                </button>
                <button type="button" disabled={updatingId === r.id} onClick={() => void updateStatus(r.id, 'dismissed')}>
                  Dismiss
                </button>
              </>
            ) : (
              <button type="button" disabled={updatingId === r.id} onClick={() => void updateStatus(r.id, 'open')}>
                Reopen
              </button>
            )}
          </div>
        </article>
      ))}
    </section>
  )
}
