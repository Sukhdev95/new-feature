import { useEffect, useState } from 'react'
import { X, CheckCircle, ShieldAlert, Ban, ClipboardCheck } from 'lucide-react'
import { supabase } from '../../lib/supabase'
import type { Question, ReviewStatus, ReviewVerification } from './questionBank.types'

// Complete Question Preview Modal
// =====================================================

export default function QuestionPreview({
  question,
  onClose,
  onReview,
  onSaveVerification,
}: {
  question: Question
  onClose: () => void
  onReview: (
    status: ReviewStatus,
    verification?: ReviewVerification,
  ) => Promise<boolean>
  onSaveVerification: (verification: ReviewVerification, goNext: boolean) => Promise<boolean>
}) {

  const [options, setOptions] = useState<
    { id: string; hi: string; en: string; correct: boolean }[]
  >([])

  const [explanation, setExplanation] = useState<{
    hi: string
    en: string
  }>({ hi: '', en: '' })

  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [reviewLoading, setReviewLoading] = useState(false)
  const [savingVerification, setSavingVerification] = useState(false)

  // Admin Verification Checkboxes की Local State
  const [verificationState, setVerificationState] = useState<{
    questionId: string
    value: ReviewVerification
  }>(() => ({
    questionId: question.id,
    value: {
      source_verified: question.source_verified,
      answer_verified: question.answer_verified,
      fact_verified: question.fact_verified,
    },
  }))

  const verification: ReviewVerification =
    verificationState.questionId === question.id
      ? verificationState.value
      : {
          source_verified: question.source_verified,
          answer_verified: question.answer_verified,
          fact_verified: question.fact_verified,
        }

  const setVerification = (
    updater:
      | ReviewVerification
      | ((previous: ReviewVerification) => ReviewVerification),
  ) => {
    setVerificationState(previous => {
      const current =
        previous.questionId === question.id
          ? previous.value
          : {
              source_verified: question.source_verified,
              answer_verified: question.answer_verified,
              fact_verified: question.fact_verified,
            }

      return {
        questionId: question.id,
        value:
          typeof updater === 'function'
            ? updater(current)
            : updater,
      }
    })
  }

  const allVerified =
    verification.source_verified &&
    verification.answer_verified &&
    verification.fact_verified
  
  // Options, Answer और Explanation Load करें
  useEffect(() => {
    let isMounted = true

    async function loadPreview() {
      setLoading(true)
      setError('')

      try {
        const [
          optionResult,
          answerResult,
          explanationResult,
        ] = await Promise.all([
          supabase
            .from('question_options')
            .select('id,option_text,option_text_hi,option_text_en,sort_order')
            .eq('question_id', question.id)
            .order('sort_order'),

          supabase
            .from('question_answers')
            .select('correct_option_id')
            .eq('question_id', question.id)
            .limit(1),

          supabase
            .from('question_explanations')
            .select('explanation_text,explanation_text_hi,explanation_text_en')
            .eq('question_id', question.id)
            .limit(1),
        ])

        if (optionResult.error) throw optionResult.error
        if (answerResult.error) throw answerResult.error
        if (explanationResult.error) throw explanationResult.error

        if (!isMounted) return

        const correctId = answerResult.data?.[0]?.correct_option_id

        setOptions(
          (optionResult.data || []).map(option => ({
            id: option.id,
            hi: option.option_text_hi || option.option_text || '',
            en: option.option_text_en || '',
            correct: option.id === correctId,
          })),
        )

        const explanationRow = explanationResult.data?.[0]

        setExplanation({
          hi:
            explanationRow?.explanation_text_hi ||
            explanationRow?.explanation_text ||
            '',
          en: explanationRow?.explanation_text_en || '',
        })
      } catch (err) {
        if (isMounted) {
          setError(
            err instanceof Error ? err.message : 'Preview Load नहीं हुआ।',
          )
        }
      } finally {
        if (isMounted) setLoading(false)
      }
    }

    void loadPreview()

    return () => {
      isMounted = false
    }
  }, [question.id])

  async function handleSaveVerification(goNext: boolean): Promise<void> {
    setSavingVerification(true)
    setError('')
    try {
      const saved = await onSaveVerification(verification, goNext)
      if (!saved) setError('Verification Save नहीं हुई। दोबारा प्रयास करें।')
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Verification Save नहीं हुई।')
    } finally {
      setSavingVerification(false)
    }
  }

  async function handleReview(status: ReviewStatus): Promise<boolean> {
    if (status === 'approved' && !allVerified) {
      setError(
        'Approval से पहले Source, Answer और Fact तीनों Verify करना आवश्यक है।',
      )
      return false
    }

    setReviewLoading(true)
    setError('')

    try {
      // Approval से पहले Verification को अलग DB write में Save करें।
      // इससे Database Trigger पुराने persisted flags की भी पुष्टि कर सकता है।
      if (status === 'approved') {
        const saved = await onSaveVerification(verification, false)
        if (!saved) {
          setError('Verification Save नहीं हुई। Approval रोक दिया गया है।')
          return false
        }
      }

      const success = await onReview(status, verification)
      return success
    } catch (err) {
      setError(
        err instanceof Error ? err.message : 'Review Update नहीं हुआ।',
      )
      return false
    } finally {
      setReviewLoading(false)
    }
  }

  return (
    <div className="q-preview-overlay">
      <div className="q-preview-modal q-quality-preview-modal">
        <div className="q-preview-heading">
          <h3>Question Review</h3>

          <button type="button" onClick={onClose}>
            <X size={19} />
          </button>
        </div>

        {/* Question Origin: PYQ या Practice */}
        <div className="q-preview-section">
          <h4>Question Classification / प्रश्न का प्रकार</h4>
          {question.question_origin === 'pyq' ? (
            <>
              <p><strong>Previous Year Question (PYQ)</strong></p>
              <p>Original Exam: {question.original_exam_name || 'Not Available'}</p>
              <p>Exam Year: {question.original_exam_year || 'Not Available'}</p>
            </>
          ) : question.question_origin === 'practice' ? (
            <p><strong>Practice Question / अभ्यास प्रश्न</strong></p>
          ) : (
            <p>Unclassified / Legacy Question — Migration और Admin Classification बाकी है।</p>
          )}
        </div>

        {/* Question Text */}
        <div className="q-preview-section">
          <h4>Question / प्रश्न</h4>

          <p><strong>हिंदी प्रश्न</strong></p>
          <p>{question.question_text_hi || 'हिंदी प्रश्न उपलब्ध नहीं है।'}</p>

          <p className="q-preview-english"><strong>English Question</strong></p>
          <p className="q-preview-english">
            {question.question_text_en || 'English question not available.'}
          </p>

          {/* Question की Multiple Images और पुरानी Single Image दोनों दिखाएँ */}
          {(() => {
            const savedMedia = Array.isArray(question.question_media)
              ? question.question_media
                  .filter((item: any) => item && typeof item.url === 'string')
                  .slice(0, 5)
              : []

            const images = savedMedia.length > 0
              ? savedMedia
              : question.question_image_url
                ? [{ url: question.question_image_url }]
                : []

            if (images.length === 0) return null

            return (
              <div style={{
                display: 'grid',
                gridTemplateColumns: 'repeat(auto-fit,minmax(180px,1fr))',
                gap: 12,
                margin: '14px 0',
              }}>
                {images.map((item: any, index: number) => (
                  <div
                    key={item.path || item.url || index}
                    style={{
                      border: '1px solid var(--admin-border)',
                      borderRadius: 10,
                      padding: 8,
                      background: 'var(--admin-surface-raised)',
                    }}
                  >
                    <img
                      src={item.url}
                      alt={`Question image ${index + 1}`}
                      style={{
                        width: '100%',
                        maxHeight: 260,
                        objectFit: 'contain',
                        display: 'block',
                      }}
                    />
                  </div>
                ))}
              </div>
            )
          })()}
        </div>

        {/* Options */}
        <div className="q-preview-section">
          <h4>Options / विकल्प और Correct Answer / सही उत्तर</h4>

          {loading ? (
            <p>Loading Question Data...</p>
          ) : error ? (
            <p className="q-preview-error">{error}</p>
          ) : options.length === 0 ? (
            <p>कोई Option उपलब्ध नहीं है।</p>
          ) : (
            <div className="q-preview-options">
              {options.map((option, index) => (
                <div
                  key={option.id}
                  className={
                    option.correct
                      ? 'q-preview-correct'
                      : 'q-preview-option'
                  }
                >
                  <strong>{String.fromCharCode(65 + index)}.</strong>

                  <span>
                    <strong>हिंदी:</strong> {option.hi || 'उपलब्ध नहीं'}
                    <small>
                      <strong>English:</strong> {option.en || 'Not available'}
                    </small>
                  </span>

                  {option.correct && (
                    <CheckCircle size={17} />
                  )}
                </div>
              ))}
            </div>
          )}
        </div>

        {/* Explanation */}
        <div className="q-preview-section">
          <h4>Explanation / व्याख्या</h4>

          {loading ? (
            <p>Loading...</p>
          ) : explanation.hi || explanation.en ? (
            <>
              <p><strong>हिंदी व्याख्या</strong></p>
              <p>{explanation.hi || 'हिंदी व्याख्या उपलब्ध नहीं है।'}</p>
              <p className="q-preview-english"><strong>English Explanation</strong></p>
              <p className="q-preview-english">
                {explanation.en || 'English explanation not available.'}
              </p>
            </>
          ) : (
            <p>Explanation उपलब्ध नहीं है।</p>
          )}
        </div>

        {/* Source Metadata: Admin Only */}
        <div className="q-preview-section q-preview-source">
          <h4><ShieldAlert size={16} /> Source Verification (Admin Only)</h4>

          <p>
            <strong>Source Name:</strong>{' '}
            {question.source_name || 'Not Available'}
          </p>

          <p>
            <strong>Source Title:</strong>{' '}
            {question.source_title || 'Not Available'}
          </p>

          <p>
            <strong>Source Page / Section:</strong>{' '}
            {question.source_page || 'Not Available'}
          </p>

          <p>
            <strong>Source URL:</strong>{' '}
            {question.source_url ? (
              <a
                href={question.source_url}
                target="_blank"
                rel="noopener noreferrer"
              >
                Source खोलें
              </a>
            ) : (
              'Not Available'
            )}
          </p>
        </div>

        {/* Review & Verification */}
        <div className="q-preview-section">
          <div className="q-preview-quality-score">
            <strong>Review Status</strong>
            <span
              className={`q-review-tag q-review-${question.review_status}`}
            >
              {question.review_status.toUpperCase()}
            </span>
          </div>

          {/* Admin Verification Checklist */}
          <div className="q-preview-section q-admin-verification">
            <h4>
              <ClipboardCheck size={17} />
              Final Admin Verification
            </h4>

            <p>
              Approval से पहले प्रत्येक बिंदु की वास्तविक Source से जाँच करें।
            </p>

            <label className="q-verification-item">
              <input
                type="checkbox"
                checked={verification.source_verified}
                onChange={event =>
                  setVerification(previous => ({
                    ...previous,
                    source_verified: event.target.checked,
                  }))
                }
                disabled={reviewLoading}
              />
              <span>
                <strong>Source Verified</strong>
                <small>दिया गया Source विश्वसनीय है और संबंधित जानकारी का समर्थन करता है।</small>
              </span>
            </label>

            <label className="q-verification-item">
              <input
                type="checkbox"
                checked={verification.answer_verified}
                onChange={event =>
                  setVerification(previous => ({
                    ...previous,
                    answer_verified: event.target.checked,
                  }))
                }
                disabled={reviewLoading}
              />
              <span>
                <strong>Answer Verified</strong>
                <small>Correct Option को Source से मिलाकर जाँच लिया गया है।</small>
              </span>
            </label>

            <label className="q-verification-item">
              <input
                type="checkbox"
                checked={verification.fact_verified}
                onChange={event =>
                  setVerification(previous => ({
                    ...previous,
                    fact_verified: event.target.checked,
                  }))
                }
                disabled={reviewLoading}
              />
              <span>
                <strong>Fact Verified</strong>
                <small>Question में दिए गए तथ्य की स्वतंत्र रूप से पुष्टि कर ली गई है।</small>
              </span>
            </label>

            <p className={allVerified ? 'q-verification-complete' : 'q-verification-pending'}>
              {allVerified
                ? 'तीनों Verification पूरी हैं। Question Approval के लिए तैयार है।'
                : 'तीनों Checkboxes Select होने के बाद ही Approval संभव होगा।'}
            </p>
          </div>

          {question.review_note && (
            <p>
              <strong>Previous Admin Note:</strong> {question.review_note}
            </p>
          )}

          {question.reviewed_at && (
            <p>
              <strong>Last Reviewed:</strong>{' '}
              {new Date(question.reviewed_at).toLocaleString('en-IN')}
            </p>
          )}
        </div>

        {/* Marks */}
        <div className="q-preview-footer">
          <span>Marks: {question.marks}</span>
          <span>Negative Marks: {question.negative_marks}</span>
        </div>

        {/* Verification को Approval से अलग Save करने के Actions */}
        <div className="q-preview-review-actions">
          <button
            type="button"
            className="q-preview-save"
            disabled={loading || reviewLoading || savingVerification}
            onClick={() => void handleSaveVerification(false)}
          >
            {savingVerification ? 'Saving...' : 'Save Verification'}
          </button>
          <button
            type="button"
            className="q-preview-save"
            disabled={loading || reviewLoading || savingVerification}
            onClick={() => void handleSaveVerification(true)}
          >
            Save & Next Pending →
          </button>
        </div>

        {/* Review Actions */}
        <div className="q-preview-review-actions">
          <button
            type="button"
            className="q-preview-approve"
            disabled={loading || reviewLoading || savingVerification}
            onClick={() => void handleReview('approved')}
          >
            <CheckCircle size={16} />
            Approve
          </button>

          <button
            type="button"
            className="q-preview-reject"
            disabled={loading || reviewLoading || savingVerification}
            onClick={() => void handleReview('rejected')}
          >
            <Ban size={16} />
            Reject
          </button>
        </div>

        <button
          type="button"
          className="q-preview-close"
          onClick={onClose}
          disabled={reviewLoading || savingVerification}
        >
          Close
        </button>
      </div>
    </div>
  )
}