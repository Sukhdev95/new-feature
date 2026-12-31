import { useEffect, useRef, useState } from 'react'
import { Eye } from 'lucide-react'
import type { Question } from './questionBank.types'

type Props = {
  questions: Question[]
  questionNumberOffset: number
  loading: boolean
  reviewMode: boolean
  reviewFilter: 'all' | 'pending' | 'approved' | 'rejected'
  search: string
  allFilteredSelected: boolean
  selectedIds: string[]
  importing: boolean
  reviewing: boolean
  reviewSubjectNameMap: Map<string, string>
  reviewTopicNameMap: Map<string, string>
  onToggleSelectAll: () => void
  onToggleSelection: (id: string) => void
  onClearSearch: () => void
  onEdit: (id: string) => void
  onPreview: (question: Question) => void
  onToggleActive: (question: Question) => void
  onDelete: (question: Question) => void
}

export default function QuestionBankTable({
  questions, questionNumberOffset, loading, reviewMode, reviewFilter, search, allFilteredSelected,
  selectedIds, importing, reviewing, reviewSubjectNameMap, reviewTopicNameMap,
  onToggleSelectAll, onToggleSelection, onClearSearch, onEdit, onPreview, onToggleActive, onDelete,
}: Props) {
  const topScrollRef = useRef<HTMLDivElement | null>(null)
  const tableWrapRef = useRef<HTMLDivElement | null>(null)
  const tableRef = useRef<HTMLTableElement | null>(null)
  const syncingRef = useRef<'top' | 'bottom' | null>(null)
  const [tableScrollWidth, setTableScrollWidth] = useState(0)
  const [hasHorizontalOverflow, setHasHorizontalOverflow] = useState(false)

  useEffect(() => {
    const wrap = tableWrapRef.current
    const table = tableRef.current
    if (!wrap || !table) {
      setHasHorizontalOverflow(false)
      setTableScrollWidth(0)
      return
    }

    const measure = () => {
      const sw = table.scrollWidth
      setTableScrollWidth(sw)
      setHasHorizontalOverflow(sw > wrap.clientWidth + 2)
    }

    measure()
    const observer = new ResizeObserver(measure)
    observer.observe(wrap)
    observer.observe(table)
    return () => observer.disconnect()
  }, [questions, loading, reviewMode])

  function handleTopScroll() {
    if (syncingRef.current === 'bottom') {
      syncingRef.current = null
      return
    }
    if (topScrollRef.current && tableWrapRef.current) {
      syncingRef.current = 'top'
      tableWrapRef.current.scrollLeft = topScrollRef.current.scrollLeft
    }
  }

  function handleTableScroll() {
    if (syncingRef.current === 'top') {
      syncingRef.current = null
      return
    }
    if (topScrollRef.current && tableWrapRef.current) {
      syncingRef.current = 'bottom'
      topScrollRef.current.scrollLeft = tableWrapRef.current.scrollLeft
    }
  }

  return (
    <div className="q-table-scroll-container">
      {!loading && questions.length > 0 && hasHorizontalOverflow && (
        <div
          ref={topScrollRef}
          className="q-table-top-scrollbar"
          onScroll={handleTopScroll}
          aria-label="Horizontal table scroll"
        >
          <div style={{ width: tableScrollWidth, height: 1 }} />
        </div>
      )}

      <div
        ref={tableWrapRef}
        onScroll={handleTableScroll}
        className={`q-advanced-table-wrap q-table-viewport-scroll ${reviewMode ? 'q-review-queue-table-wrap' : ''}`}
      >
        {loading ? (
          <div className="q-advanced-empty">Loading Questions...</div>
        ) : questions.length === 0 ? (
          <div className="q-advanced-empty">
            {reviewMode && reviewFilter === 'pending' ? 'अभी कोई Pending Question Review बाकी नहीं है।' : 'इस Filter में कोई Question उपलब्ध नहीं है।'}
            {search && <button type="button" onClick={() => onClearSearch()}>Clear Search</button>}
          </div>
        ) : (
          <table ref={tableRef} className="q-advanced-table">
            <thead>
              <tr>
                <th>
                  <input
                    type="checkbox"
                    checked={allFilteredSelected}
                    onChange={onToggleSelectAll}
                  />
                </th>

                <th>#</th>
                <th>Question</th>
                {reviewMode && <th>Subject / Topic</th>}
                <th>Origin</th>
                <th>Marks</th>
                <th>Review</th>
                {reviewMode && <th>Verification</th>}
                <th>Status</th>
                <th>{reviewMode ? 'Action' : 'Preview'}</th>
              </tr>
            </thead>

            <tbody>
              {questions.map(
                (question, index) => (
                <tr key={question.id}>
                  <td>
                    <input
                      type="checkbox"
                      checked={selectedIds.includes(question.id)}
                      onChange={() => onToggleSelection(question.id)}
                    />
                  </td>

                  <td>{questionNumberOffset + index + 1}</td>

                  <td>
                    <div className="q-question-cell">
                      <strong>हिंदी प्रश्न</strong>
                      <span>
                        {question.question_text_hi || 'हिंदी प्रश्न उपलब्ध नहीं है।'}
                      </span>
                      <small>
                        <strong>English Question</strong>
                        {question.question_text_en || 'English question not available.'}
                      </small>
                    </div>
                  </td>

                  {reviewMode && (
                    <td>
                      <strong>{question.subject_id ? reviewSubjectNameMap.get(question.subject_id) || 'Legacy Subject' : 'Not mapped'}</strong>
                      <small className="q-table-subtext">
                        {question.topic_id ? reviewTopicNameMap.get(question.topic_id) || 'Legacy Topic' : 'Topic not mapped'}
                      </small>
                    </td>
                  )}

                  <td>
                    {question.question_origin === 'pyq' ? (
                      <>
                        <span className="q-review-tag q-review-approved">PYQ</span>
                        <small className="q-table-subtext">
                          {question.original_exam_name || 'Exam name missing'}
                          {question.original_exam_year ? ` · ${question.original_exam_year}` : ''}
                        </small>
                      </>
                    ) : question.question_origin === 'practice' ? (
                      <span className="q-review-tag q-review-pending">Practice</span>
                    ) : question.mapped_test_names && question.mapped_test_names.length > 0 ? (
                      <>
                        <span className="q-review-tag q-review-pending">
                          {question.mapped_test_names[0]}
                        </span>
                        {question.mapped_test_names.length > 1 && (
                          <small className="q-table-subtext">
                            +{question.mapped_test_names.length - 1} more test
                          </small>
                        )}
                      </>
                    ) : (
                      <span className="q-inactive-tag">Unclassified</span>
                    )}
                  </td>

                  <td>
                    {question.marks}
                    <small className="q-table-subtext">
                      Negative: {question.negative_marks}
                    </small>
                  </td>

                  <td>
                    <span className={`q-review-tag q-review-${question.review_status}`}>
                      {question.review_status === 'pending'
                        ? 'Pending'
                        : question.review_status === 'approved'
                          ? 'Approved'
                          : 'Rejected'}
                    </span>
                  </td>

                  {reviewMode && (
                    <td>
                      <div className="q-table-verification" title="Source, Answer और Fact verification">
                        <small className={question.source_verified ? 'is-verified' : 'is-unverified'}>S {question.source_verified ? '✓' : '–'}</small>
                        <small className={question.answer_verified ? 'is-verified' : 'is-unverified'}>A {question.answer_verified ? '✓' : '–'}</small>
                        <small className={question.fact_verified ? 'is-verified' : 'is-unverified'}>F {question.fact_verified ? '✓' : '–'}</small>
                      </div>
                      <small className="q-table-subtext">
                        {question.source_verified && question.answer_verified && question.fact_verified ? 'Ready to approve' : 'Verification pending'}
                      </small>
                    </td>
                  )}

                  <td>
                    <span
                      className={
                        question.is_active ? 'q-active-tag' : 'q-inactive-tag'
                      }
                    >
                      {question.is_active ? 'Active' : 'Inactive'}
                    </span>
                  </td>

                  <td>
                    <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
                      {!reviewMode && (
                        <button
                          type="button"
                          className="q-advanced-btn"
                          onClick={() => onEdit(question.id)}
                          disabled={loading || importing || reviewing}
                        >
                          Edit
                        </button>
                      )}
                      <button
                        type="button"
                        className="q-preview-btn"
                        onClick={() => onPreview(question)}
                      >
                        <Eye size={16} /> {reviewMode ? 'Review Question' : 'Preview'}
                      </button>
                      {!reviewMode && (
                        <>
                          <button type="button" className="q-advanced-btn"
                            onClick={() => onToggleActive(question)} disabled={loading || importing || reviewing}>
                            {question.is_active ? 'Deactivate' : 'Activate'}
                          </button>
                          <button type="button" className="q-advanced-btn"
                            onClick={() => onDelete(question)} disabled={loading || importing || reviewing}
                            style={{ color: '#dc2626', borderColor: '#dc2626' }}>Delete</button>
                        </>
                      )}
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  )
}