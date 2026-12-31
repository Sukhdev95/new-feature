import { useCallback, useEffect, useMemo, useState } from 'react'
import { RefreshCw, MessageSquare, CheckCircle2, Clock3, AlertCircle } from 'lucide-react'
import { supabase } from '../lib/supabase'

type TicketStatus = 'open' | 'in_review' | 'resolved'
type TicketFilter = 'all' | TicketStatus

type SupportTicket = {
  id: string
  user_id: string
  category: 'bug' | 'question_error' | 'suggestion' | 'account_help'
  subject: string
  message: string
  screen_context: string | null
  status: TicketStatus
  admin_note: string | null
  created_at: string
  updated_at: string
}

const CATEGORY_LABELS: Record<SupportTicket['category'], string> = {
  bug: 'App Issue / Bug',
  question_error: 'Question Error',
  suggestion: 'Suggestion',
  account_help: 'Account Help',
}

export default function SupportTicketsPage() {
  const [tickets, setTickets] = useState<SupportTicket[]>([])
  const [filter, setFilter] = useState<TicketFilter>('open')
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [updatingId, setUpdatingId] = useState<string | null>(null)
  const [noteDrafts, setNoteDrafts] = useState<Record<string, string>>({})
  const [studentCodes, setStudentCodes] = useState<Record<string, string>>({})

  const loadTickets = useCallback(async () => {
    setLoading(true)
    setError('')

    const { data, error: queryError } = await supabase
      .from('support_feedback')
      .select('id,user_id,category,subject,message,screen_context,status,admin_note,created_at,updated_at')
      .order('created_at', { ascending: false })
      .limit(200)

    if (queryError) {
      setError(queryError.message)
      setTickets([])
    } else {
      const rows = (data ?? []) as SupportTicket[]
      setTickets(rows)
      setNoteDrafts(
        Object.fromEntries(rows.map((row) => [row.id, row.admin_note ?? ''])),
      )

      const userIds = Array.from(new Set(rows.map((row) => row.user_id).filter(Boolean)))
      if (userIds.length > 0) {
        const codeRes = await supabase
          .from('profiles')
          .select('id, student_code')
          .in('id', userIds)
        if (!codeRes.error) {
          const map: Record<string, string> = {}
          for (const profile of (codeRes.data ?? []) as { id: string; student_code: string | null }[]) {
            if (profile.student_code) map[profile.id] = profile.student_code
          }
          setStudentCodes(map)
        }
      }
    }

    setLoading(false)
  }, [])

  useEffect(() => {
    let active = true
    Promise.resolve().then(() => {
      if (active) void loadTickets()
    })
    return () => {
      active = false
    }
  }, [loadTickets])

  const counts = useMemo(() => {
    let open = 0
    let inReview = 0
    let resolved = 0
    for (const t of tickets) {
      if (t.status === 'open') open += 1
      else if (t.status === 'in_review') inReview += 1
      else resolved += 1
    }
    return { all: tickets.length, open, in_review: inReview, resolved }
  }, [tickets])

  const visibleTickets = useMemo(
    () => (filter === 'all' ? tickets : tickets.filter((t) => t.status === filter)),
    [tickets, filter],
  )

  async function updateTicket(id: string, status: TicketStatus) {
    setUpdatingId(id)
    setError('')
    setNotice('')

    const adminNote = (noteDrafts[id] ?? '').trim() || null
    const { error: updateError } = await supabase
      .from('support_feedback')
      .update({
        status,
        admin_note: adminNote,
        updated_at: new Date().toISOString(),
      })
      .eq('id', id)

    if (updateError) {
      setError(updateError.message)
    } else {
      setTickets((prev) =>
        prev.map((t) =>
          t.id === id
            ? { ...t, status, admin_note: adminNote, updated_at: new Date().toISOString() }
            : t,
        ),
      )
      setNotice(`Ticket status "${status}" में अपडेट हो गया।`)
    }

    setUpdatingId(null)
  }

  function formatDate(iso: string) {
    const d = new Date(iso)
    if (Number.isNaN(d.getTime())) return '—'
    return d.toLocaleString('en-IN', {
      day: '2-digit',
      month: 'short',
      year: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
    })
  }

  return (
    <section className="students-page">
      <div className="students-directory-panel">
        <div className="students-directory-heading">
          <div>
            <span className="students-section-kicker">STUDENT SUPPORT</span>
            <h2>Support Tickets & Feedback</h2>
            <p>ऐप से आए bug reports, सुझाव और account help requests यहाँ देखें और resolve करें।</p>
          </div>
          <button
            type="button"
            className="students-refresh-button"
            onClick={() => void loadTickets()}
            disabled={loading}
          >
            <RefreshCw size={16} className={loading ? 'students-spin' : ''} />
            {loading ? 'Refreshing...' : 'Refresh'}
          </button>
        </div>

        <div className="students-filter-group" style={{ marginTop: 12 }} aria-label="Filter support tickets">
          {(['all', 'open', 'in_review', 'resolved'] as TicketFilter[]).map((key) => (
            <button
              key={key}
              type="button"
              className={filter === key ? 'active' : ''}
              onClick={() => setFilter(key)}
            >
              {key === 'all'
                ? 'All'
                : key === 'open'
                  ? 'Open'
                  : key === 'in_review'
                    ? 'In Review'
                    : 'Resolved'}{' '}
              <span>{counts[key]}</span>
            </button>
          ))}
        </div>

        {notice && (
          <div
            role="status"
            style={{
              marginTop: 12,
              padding: '10px 14px',
              borderRadius: 10,
              background: 'var(--tk-success-bg)',
              color: 'var(--tk-success-text)',
              fontSize: 13,
              fontWeight: 600,
            }}
          >
            {notice}
          </div>
        )}

        {error && (
          <div className="students-error" role="alert" style={{ marginTop: 12 }}>
            <strong>Support Tickets Error</strong>
            <span>{error}</span>
            <button type="button" onClick={() => void loadTickets()}>Try Again</button>
          </div>
        )}

        {loading ? (
          <div className="students-state" style={{ marginTop: 16 }}>
            <RefreshCw size={24} className="students-spin" />
            <strong>Tickets Load हो रहे हैं...</strong>
          </div>
        ) : visibleTickets.length === 0 ? (
          <div className="students-state" style={{ marginTop: 16 }}>
            <MessageSquare size={26} />
            <strong>इस filter में कोई ticket नहीं मिला।</strong>
          </div>
        ) : (
          <div style={{ display: 'grid', gap: 12, marginTop: 16 }}>
            {visibleTickets.map((ticket) => (
              <article
                key={ticket.id}
                style={{
                  border: '1px solid var(--admin-border)',
                  borderRadius: 14,
                  padding: 16,
                  background: 'var(--admin-surface)',
                  display: 'grid',
                  gap: 10,
                }}
              >
                <div style={{ display: 'flex', justifyContent: 'space-between', gap: 10, flexWrap: 'wrap', alignItems: 'center' }}>
                  <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
                    <span
                      style={{
                        display: 'inline-flex',
                        alignItems: 'center',
                        gap: 5,
                        padding: '4px 10px',
                        borderRadius: 999,
                        fontSize: 12,
                        fontWeight: 700,
                        background:
                          ticket.status === 'resolved'
                            ? 'var(--tk-success-bg)'
                            : ticket.status === 'in_review'
                              ? 'rgba(217, 119, 6, 0.14)'
                              : 'var(--tk-danger-bg)',
                        color:
                          ticket.status === 'resolved'
                            ? 'var(--tk-success-text)'
                            : ticket.status === 'in_review'
                              ? '#b45309'
                              : 'var(--tk-danger-text)',
                      }}
                    >
                      {ticket.status === 'resolved' ? (
                        <CheckCircle2 size={13} />
                      ) : ticket.status === 'in_review' ? (
                        <Clock3 size={13} />
                      ) : (
                        <AlertCircle size={13} />
                      )}
                      {ticket.status === 'in_review' ? 'In Review' : ticket.status === 'resolved' ? 'Resolved' : 'Open'}
                    </span>
                    <span style={{ fontSize: 12, fontWeight: 700, color: 'var(--admin-muted)' }}>
                      {CATEGORY_LABELS[ticket.category] || ticket.category}
                    </span>
                  </div>
                  <small style={{ color: 'var(--admin-muted)', fontSize: 12 }}>
                    Student ID: {studentCodes[ticket.user_id] || `${ticket.user_id.slice(0, 8)}...`} · {formatDate(ticket.created_at)}
                  </small>
                </div>

                <div>
                  <strong style={{ fontSize: 15, color: 'var(--admin-text)' }}>{ticket.subject}</strong>
                  <p style={{ margin: '6px 0 0', fontSize: 13.5, color: 'var(--admin-text)', whiteSpace: 'pre-wrap' }}>
                    {ticket.message}
                  </p>
                  {ticket.screen_context && (
                    <small style={{ display: 'block', marginTop: 4, color: 'var(--admin-muted)' }}>
                      Screen: {ticket.screen_context}
                    </small>
                  )}
                </div>

                <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
                  <input
                    type="text"
                    placeholder="Admin note जोड़ें (optional)..."
                    value={noteDrafts[ticket.id] ?? ''}
                    onChange={(event) =>
                      setNoteDrafts((prev) => ({ ...prev, [ticket.id]: event.target.value }))
                    }
                    style={{
                      flex: '1 1 220px',
                      padding: '8px 11px',
                      borderRadius: 9,
                      border: '1px solid var(--admin-input-border)',
                      background: 'var(--admin-surface)',
                      color: 'var(--admin-text)',
                      fontSize: 13,
                    }}
                  />
                  <button
                    type="button"
                    className="students-reset-button"
                    disabled={updatingId === ticket.id}
                    onClick={() => void updateTicket(ticket.id, 'open')}
                  >
                    Open
                  </button>
                  <button
                    type="button"
                    className="students-reset-button"
                    disabled={updatingId === ticket.id}
                    onClick={() => void updateTicket(ticket.id, 'in_review')}
                  >
                    In Review
                  </button>
                  <button
                    type="button"
                    className="students-view-button"
                    disabled={updatingId === ticket.id}
                    onClick={() => void updateTicket(ticket.id, 'resolved')}
                  >
                    <CheckCircle2 size={14} />
                    {updatingId === ticket.id ? 'Saving...' : 'Mark Resolved'}
                  </button>
                </div>
              </article>
            ))}
          </div>
        )}
      </div>
    </section>
  )
}
