import { useCallback, useEffect, useMemo, useState } from 'react'
import { Activity, Search, RefreshCw, Download, Clock3, ShieldCheck } from 'lucide-react'
import { supabase } from '../lib/supabase'

type ReviewRow = {
  question_id: string
  review_status: 'pending' | 'approved' | 'rejected'
  quality_score: number
  review_note: string | null
  reviewed_by: string | null
  reviewed_at: string | null
  source_verified: boolean
  answer_verified: boolean
  fact_verified: boolean
}
type HistoryItem = ReviewRow & {
  question_hi: string
  question_en: string
  bank_label: string
  reviewer_name: string
}

export default function QuestionReviewHistoryPage() {
  const [items, setItems] = useState<HistoryItem[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [search, setSearch] = useState('')
  const [status, setStatus] = useState('all')
  const [reviewerFilter, setReviewerFilter] = useState('all')
  const [dateFilter, setDateFilter] = useState<'all' | 'today' | '7d' | '30d'>('all')
  const [verificationFilter, setVerificationFilter] = useState<'all' | 'verified' | 'incomplete'>('all')
  const [filterNow, setFilterNow] = useState(() => Date.now())

  const loadHistory = useCallback(async () => {
    setLoading(true)
    setError('')
    try {
      // मौजूदा Table में प्रत्येक Question की latest review state है।
      // सभी उपलब्ध Rows को batches में पढ़ें; UI की 500-row सीमा हटाएँ।
      const pageSize = 500
      let offset = 0
      let totalRows = 0
      const rows: ReviewRow[] = []

      do {
        const { data, count, error: reviewError } = await supabase
          .from('question_quality_reviews')
          .select(
            'question_id,review_status,quality_score,review_note,reviewed_by,reviewed_at,source_verified,answer_verified,fact_verified',
            { count: 'exact' },
          )
          .not('reviewed_at', 'is', null)
          .order('reviewed_at', { ascending: false })
          .range(offset, offset + pageSize - 1)

        if (reviewError) throw reviewError

        const pageRows = (data || []) as ReviewRow[]
        if (offset === 0) totalRows = count ?? pageRows.length
        rows.push(...pageRows)

        // यदि Supabase की server row limit 500 से कम हो तो भी अगला Batch पढ़ें
        if (pageRows.length === 0) break
        offset += pageRows.length
      } while (offset < totalRows)

      if (!rows.length) {
        setItems([])
        return
      }

      // बड़े ID sets को छोटे Batches में बाँटें ताकि URL/Query limits न आएँ
      const questionIds = [...new Set(rows.map(row => row.question_id))]
      const reviewerIds = [...new Set(rows.map(row => row.reviewed_by).filter((id): id is string => !!id))]

      const questions: Array<{
        id: string
        question_text_hi: string | null
        question_text_en: string | null
        question_text: string | null
      }> = []

      for (let index = 0; index < questionIds.length; index += 100) {
        const { data, error: questionsError } = await supabase
          .from('questions')
          .select('id,question_text_hi,question_text_en,question_text')
          .in('id', questionIds.slice(index, index + 100))
        if (questionsError) throw questionsError
        questions.push(...(data || []))
      }

      const reviewerRows: Array<{ id: string; full_name: string | null }> = []
      for (let index = 0; index < reviewerIds.length; index += 100) {
        const { data, error: reviewersError } = await supabase
          .from('profiles')
          .select('id,full_name')
          .in('id', reviewerIds.slice(index, index + 100))
        if (reviewersError) throw reviewersError
        reviewerRows.push(...(data || []))
      }


      const questionMap = new Map(questions.map(question => [question.id, question]))
      const reviewerMap = new Map(reviewerRows.map(profile => [profile.id, profile.full_name || 'Admin']))

      setItems(rows.map(row => {
        const question = questionMap.get(row.question_id)
        return {
          ...row,
          question_hi: question?.question_text_hi || question?.question_text || 'Question उपलब्ध नहीं',
          question_en: question?.question_text_en || '',
          bank_label: question ? 'Independent Question Bank' : 'Question उपलब्ध नहीं',
          reviewer_name: row.reviewed_by ? (reviewerMap.get(row.reviewed_by) || 'Admin') : 'Unknown Admin',
        }
      }))
      setFilterNow(Date.now())
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Review History लोड नहीं हो सकी।')
      setItems([])
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    let active = true
    Promise.resolve().then(() => {
      if (active) void loadHistory()
    })
    return () => { active = false }
  }, [loadHistory])

  const counts = useMemo(() => ({
    all: items.length,
    approved: items.filter(item => item.review_status === 'approved').length,
    rejected: items.filter(item => item.review_status === 'rejected').length,
    pending: items.filter(item => item.review_status === 'pending').length,
  }), [items])

  const reviewers = useMemo(() => {
    const names = new Set<string>()
    for (const item of items) {
      if (item.reviewer_name) names.add(item.reviewer_name)
    }
    return [...names].sort((a, b) => a.localeCompare(b))
  }, [items])

  const hasActiveFilters =
    search.trim().length > 0 ||
    status !== 'all' ||
    reviewerFilter !== 'all' ||
    dateFilter !== 'all' ||
    verificationFilter !== 'all'

  const filtered = useMemo(() => {
    const term = search.trim().toLocaleLowerCase()
    const todayStart = new Date(filterNow)
    todayStart.setHours(0, 0, 0, 0)

    return items.filter(item => {
      const statusMatch = status === 'all' || item.review_status === status
      if (!statusMatch) return false

      if (reviewerFilter !== 'all' && item.reviewer_name !== reviewerFilter) return false

      if (verificationFilter !== 'all') {
        const isFullyVerified = item.source_verified && item.answer_verified && item.fact_verified
        if (verificationFilter === 'verified' && !isFullyVerified) return false
        if (verificationFilter === 'incomplete' && isFullyVerified) return false
      }

      if (dateFilter !== 'all') {
        if (!item.reviewed_at) return false
        const reviewedTime = new Date(item.reviewed_at).getTime()
        if (Number.isNaN(reviewedTime)) return false
        if (dateFilter === 'today' && reviewedTime < todayStart.getTime()) return false
        if (dateFilter === '7d' && filterNow - reviewedTime > 7 * 24 * 60 * 60 * 1000) return false
        if (dateFilter === '30d' && filterNow - reviewedTime > 30 * 24 * 60 * 60 * 1000) return false
      }

      const searchMatch = !term || [item.question_hi, item.question_en, item.bank_label, item.reviewer_name, item.review_note || ''].some(value => value.toLocaleLowerCase().includes(term))
      return searchMatch
    })
  }, [items, search, status, reviewerFilter, dateFilter, verificationFilter, filterNow])

  function exportCSV() {
    const headers = ['Reviewed At','Status','Question Hindi','Question English','Question Bank','Reviewer','Quality Score','Review Note','Source Verified','Answer Verified','Fact Verified']
    const escape = (value: unknown) => '"' + String(value ?? '').replace(/"/g, '""') + '"'
    const lines = [headers, ...filtered.map(item => [
      item.reviewed_at, item.review_status, item.question_hi, item.question_en, item.bank_label,
      item.reviewer_name, item.quality_score, item.review_note,
      item.source_verified, item.answer_verified, item.fact_verified,
    ])].map(row => row.map(escape).join(',')).join('\r\n')
    const url = URL.createObjectURL(new Blob(['\uFEFF' + lines], { type: 'text/csv;charset=utf-8;' }))
    const link = document.createElement('a')
    link.href = url
    link.download = `testkosh-question-review-history-${new Date().toISOString().slice(0, 10)}.csv`
    link.click()
    URL.revokeObjectURL(url)
  }

  return (
    <section className="review-history-page">
      <div className="review-history-hero">
        <div>
          <span>TESTKOSH · QUALITY AUDIT</span>
          <h3>Question Review History</h3>
          <p>Previously reviewed questions, reviewer details और उपलब्ध verification status देखें।</p>
        </div>
        <div className="review-history-actions">
          <button type="button" onClick={() => void loadHistory()} disabled={loading}><RefreshCw size={15}/> Refresh</button>
          <button type="button" onClick={exportCSV} disabled={!filtered.length}><Download size={15}/> Export CSV</button>
        </div>
      </div>

      <div className="review-history-notice">
        <ShieldCheck size={17}/>
        <span>ध्यान दें: यह मौजूदा <strong>question_quality_reviews</strong> रिकॉर्ड में उपलब्ध latest review state दिखाता है। यह immutable event-by-event audit log नहीं है। पुराने बदलावों का रिकॉर्ड तभी दिखेगा जब Database अलग से event history store करता हो।</span>
      </div>

      <div className="review-history-stats">
        <article><span>Total Recorded Reviews</span><strong>{counts.all}</strong><small>Reviewed questions</small></article>
        <article><span>Approved</span><strong>{counts.approved}</strong><small>Approved status</small></article>
        <article><span>Rejected</span><strong>{counts.rejected}</strong><small>Correction required</small></article>
        <article><span>Pending</span><strong>{counts.pending}</strong><small>Pending status with review date</small></article>
      </div>

      <div className="review-history-toolbar" style={{ flexWrap: 'wrap', gap: 10 }}>
        <label className="review-history-search"><Search size={16}/><input value={search} onChange={event => setSearch(event.target.value)} placeholder="Question, Bank, Reviewer या Note खोजें"/>{search && <button type="button" onClick={() => setSearch('')}>×</button>}</label>
        <select value={status} onChange={event => setStatus(event.target.value)} aria-label="Filter by review status">
          <option value="all">All Status ({counts.all})</option>
          <option value="approved">Approved ({counts.approved})</option>
          <option value="rejected">Rejected ({counts.rejected})</option>
          <option value="pending">Pending ({counts.pending})</option>
        </select>
        {reviewers.length > 0 && (
          <select value={reviewerFilter} onChange={event => setReviewerFilter(event.target.value)} aria-label="Filter by reviewer">
            <option value="all">All Reviewers</option>
            {reviewers.map(name => <option key={name} value={name}>{name}</option>)}
          </select>
        )}
        <select
          value={dateFilter}
          onChange={event => {
            setFilterNow(Date.now())
            setDateFilter(event.target.value as 'all' | 'today' | '7d' | '30d')
          }}
          aria-label="Filter by date range"
        >
          <option value="all">All Time</option>
          <option value="today">Today</option>
          <option value="7d">Last 7 Days</option>
          <option value="30d">Last 30 Days</option>
        </select>
        <select value={verificationFilter} onChange={event => setVerificationFilter(event.target.value as 'all' | 'verified' | 'incomplete')} aria-label="Filter by verification">
          <option value="all">All Verifications</option>
          <option value="verified">Fully Verified (3/3)</option>
          <option value="incomplete">Incomplete Verification</option>
        </select>
        {hasActiveFilters && (
          <button
            type="button"
            onClick={() => {
              setSearch('')
              setStatus('all')
              setReviewerFilter('all')
              setDateFilter('all')
              setVerificationFilter('all')
            }}
            style={{ padding: '8px 12px', borderRadius: 8, border: '1px solid var(--admin-border)', background: 'var(--admin-surface-soft)', color: 'var(--tk-primary)', fontSize: 12, fontWeight: 700, cursor: 'pointer' }}
          >
            Clear Filters ({filtered.length}/{items.length})
          </button>
        )}
      </div>

      {error && <div className="review-history-error">{error}</div>}
      <div className="review-history-table-wrap">
        {loading ? <div className="review-history-empty"><RefreshCw size={20}/> Review History लोड हो रही है...</div>
          : filtered.length === 0 ? <div className="review-history-empty"><Activity size={24}/><strong>कोई Review Record नहीं मिला</strong><span>Search या Status Filter बदलकर देखें।</span></div>
          : <table className="review-history-table">
            <thead><tr><th>Review Date</th><th>Question / Bank</th><th>Reviewer</th><th>Status</th><th>Quality</th><th>Verification</th><th>Review Note</th></tr></thead>
            <tbody>{filtered.map(item => <tr key={item.question_id}>
              <td><span className="review-history-date">{item.reviewed_at ? new Date(item.reviewed_at).toLocaleString() : '—'}</span></td>
              <td><strong>{item.question_hi}</strong>{item.question_en && <small>{item.question_en}</small>}<small>{item.bank_label}</small></td>
              <td>{item.reviewer_name}</td>
              <td><span className={`review-history-status ${item.review_status}`}>{item.review_status}</span></td>
              <td>{Number(item.quality_score || 0)}%</td>
              <td><span className="review-history-checks"><span>{item.source_verified ? '✓' : '–'} Source</span><span>{item.answer_verified ? '✓' : '–'} Answer</span><span>{item.fact_verified ? '✓' : '–'} Fact</span></span></td>
              <td className="review-history-note">{item.review_note || '—'}</td>
            </tr>)}</tbody>
          </table>}
      </div>
      <p className="review-history-footnote"><Clock3 size={14}/> मौजूदा Review Table में उपलब्ध सभी latest review records दिखाए जा रहे हैं।</p>
    </section>
  )
}