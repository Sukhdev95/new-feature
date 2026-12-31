// Shared Question Bank types
// Question और Admin-only Source / Review की जानकारी
export type Question = {
  id: string
  subject_id: string | null
  topic_id: string | null
  question_text: string
  question_text_hi: string | null
  question_text_en: string | null
  question_image_url?: string | null
  question_media?: {
    url: string
    path?: string
    mime_type?: string
    size_bytes?: number
    sort_order?: number
  }[] | null
  question_type?: string | null
  // PYQ / Practice की उत्पत्ति; पुरानी Rows में null रह सकता है।
  question_origin?: 'pyq' | 'practice' | null
  original_exam_name?: string | null
  original_exam_year?: number | null
  mapped_test_names?: string[]
  marks: number
  negative_marks: number
  sort_order: number
  is_active: boolean

  // ये Fields केवल Admin Question Bank में उपयोग होंगी
  source_name: string | null
  source_title: string | null
  source_url: string | null
  source_page: string | null

  review_status: ReviewStatus
  quality_score: number
  quality_issues: string[]
  // Admin Quality Review की जानकारी
  review_note: string | null
  reviewed_by: string | null
  reviewed_at: string | null

  // Approval से पहले Admin की तीन अनिवार्य Verifications
  source_verified: boolean
  answer_verified: boolean
  fact_verified: boolean

  // Quality Score के लिए संबंधित Database Data
  options_count: number
  has_correct_answer: boolean
  has_explanation: boolean
}

export type ReviewStatus = 'pending' | 'approved' | 'rejected'

export type ImportRow = {
  question_hi: string
  question_en: string
  option_a_hi: string
  option_a_en: string
  option_b_hi: string
  option_b_en: string
  option_c_hi: string
  option_c_en: string
  option_d_hi: string
  option_d_en: string
  correct_option: string
  explanation_hi: string
  explanation_en: string
  marks: string
  negative_marks: string
  sort_order: string
  question_origin: string
  original_exam_name: string
  original_exam_year: string
  source_name: string
  source_title: string
  source_url: string
  source_page: string
}

export type ImportError = {
  row: number
  message: string
}

export type QuestionOption = {
  id: string
  question_id: string
  option_text: string
  option_text_hi: string | null
  option_text_en: string | null
  sort_order: number
}

export type QuestionSource = {
  question_id: string
  source_name: string
  source_title: string
  source_url: string
  source_page: string | null
}

export type QuestionAnswer = {
  question_id: string
  correct_option_id: string
}

export type QuestionExplanation = {
  question_id: string
  explanation_text: string | null
  explanation_text_hi: string | null
  explanation_text_en: string | null
}

export type QualityReview = {
  question_id: string
  review_status: ReviewStatus
  quality_score: number
  quality_issues: unknown
  review_note: string | null
  reviewed_by: string | null
  reviewed_at: string | null

  // Database से Verification Status प्राप्त होंगे
  source_verified: boolean
  answer_verified: boolean
  fact_verified: boolean
}

// Approve करने के लिए आवश्यक Verification Data
export type ReviewVerification = {
  source_verified: boolean
  answer_verified: boolean
  fact_verified: boolean
}

export type Props = {
  // Global Review Mode में Test/Subject/Topic चुनना जरूरी नहीं
  testId?: string
  // Test Studio में चुनी हुई Category का Folder Context
  category?: BankCategory
  subjectId?: string
  topicId?: string
  // Existing Test के सभी Topics दिखाते हुए CSV Import का Default Topic अलग रखें।
  importTopicId?: string
  reviewMode?: boolean
  // केवल CSV Import UI दिखाने के लिए; बाकी Question Bank UI सामान्य स्क्रीन में रहेगा
  importOnly?: boolean
  onComplete: () => void

  // Dashboard से आने पर सभी Tests के Pending Questions दिखेंगे
  initialReviewStatus?: ReviewStatus
}

export type BankCategory = 'pyq' | 'mcq' | 'subject_topic' | 'current_affairs' | 'daily_quiz'