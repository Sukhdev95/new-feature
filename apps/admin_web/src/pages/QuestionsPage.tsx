import QuestionBankAdvanced from './QuestionBankAdvanced'

// Test Builder से आने वाले Optional Filters
type QuestionsPageProps = {
  preselectedTestId?: string | null
  preselectedSubjectId?: string | null
  preselectedTopicId?: string | null
  onComplete?: () => void
}

// Questions अब किसी Test के अंदर Store नहीं होते।
// यह Page स्वतंत्र Question Bank दिखाता है; Test में प्रश्न जोड़ने का काम Mapping से होगा।
export default function QuestionsPage({
  preselectedTestId,
  preselectedSubjectId,
  preselectedTopicId,
  onComplete,
}: QuestionsPageProps) {
  return (
    <QuestionBankAdvanced
      testId={preselectedTestId || undefined}
      subjectId={preselectedSubjectId || undefined}
      topicId={preselectedTopicId || undefined}
      importTopicId={preselectedTopicId || undefined}
      onComplete={() => {
        // Parent Test Builder को भी Publish Readiness Refresh करने दें।
        onComplete?.()
      }}
    />
  )
}