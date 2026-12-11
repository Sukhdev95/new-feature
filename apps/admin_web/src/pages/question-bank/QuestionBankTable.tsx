import { Eye } from 'lucide-react'
import type { Question } from './questionBank.types'

type Props = {
  questions: Question[]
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
}

export default function QuestionBankTable({
  questions, loading, reviewMode, reviewFilter, search, allFilteredSelected,
  selectedIds, importing, reviewing, reviewSubjectNameMap, reviewTopicNameMap,
  onToggleSelectAll, onToggleSelection, onClearSearch, onEdit, onPreview,
}: Props) {
  return (
<div className={`q-advanced-table-wrap ${reviewMode ? 'q-review-queue-table-wrap' : ''}`}>
        {loading ? (
          <div className="q-advanced-empty">Loading Questions...</div>
        ) : questions.length === 0 ? (
          <div className="q-advanced-empty">
            {reviewMode && reviewFilter === 'pending' ? 'अभी कोई Pending Question Review बाकी नहीं है।' : 'इस Filter में कोई Question उपलब्ध नहीं है।'}
            {search && <button type="button" onClick={() => onClearSearch()}>Clear Search</button>}
          </div>
        ) : (
          <table className="q-advanced-table">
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
                <th>Quality</th>
                <th>Review</th>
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

                  <td>{index + 1}</td>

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
                    <span
                      className={
                        question.quality_score >= 80
                          ? 'q-quality-high'
                          : question.quality_score >= 50
                            ? 'q-quality-medium'
                            : 'q-quality-low'
                      }
                    >
                      {question.quality_score}/100
                    </span>

                    {question.quality_issues.length > 0 && (
                      <small className="q-table-subtext">
                        {question.quality_issues.length} Issues
                      </small>
                    )}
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
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
  )
}