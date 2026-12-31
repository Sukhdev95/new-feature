import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import {
  Upload,
  Download,
  Search,
  X,
  CheckCircle,
  AlertCircle,
  RefreshCw,
  FileSpreadsheet,
  Check,
  Ban,
  Clock,
  Plus,
  ShieldAlert,
} from 'lucide-react'
import { supabase } from '../lib/supabase'
import ManualQuestionForm from './ManualQuestionForm'
import EditQuestionForm from './EditQuestionForm'
import QuestionPreview from './question-bank/QuestionPreview'
import QuestionBankTable from './question-bank/QuestionBankTable'
import { QuestionBankCategories, QuestionBankTestList } from './question-bank/QuestionBankNavigation'
import type {
  BankCategory, Props, Question, ReviewStatus, ImportRow, ImportError,
  QuestionOption, QuestionSource, QuestionAnswer, QuestionExplanation,
  QualityReview, ReviewVerification,
} from './question-bank/questionBank.types'
import './question-bank/questionBank.css'
import { CSV_HEADERS, QUERY_BATCH_SIZE, downloadTemplate, parseCSV, normalizeQuestion, isValidHttpUrl, calculateQualityScore, splitIntoBatches } from './question-bank/questionBank.utils'

// =====================================================
// TestKosh Question Bank + Quality Control
// =====================================================

// Main Question Bank Component
// =====================================================

export default function QuestionBankAdvanced({
  testId,
  category,
  subjectId,
  topicId,
  importTopicId,
  onComplete,
  reviewMode = false,
  importOnly = false,
}: Props) {
  const fileInputRef = useRef<HTMLInputElement>(null)
  // Test Builder का चुना हुआ Default Topic, सामान्य Question Bank के Topic से प्राथमिक होगा।
  const [bankTestSubjectId, setBankTestSubjectId] = useState('')
  const [bankTestTopicId, setBankTestTopicId] = useState('')
  const categoryFolderName = category === 'pyq' ? 'PYQ' : category === 'mcq' ? 'MCQ Practice' : category === 'subject_topic' ? 'Subject Based Topic Test' : category === 'current_affairs' ? 'Current Affairs' : category === 'daily_quiz' ? 'Daily Quiz' : ''
  const effectiveSubjectId = subjectId || bankTestSubjectId
  const effectiveTopicId = importTopicId || topicId || bankTestTopicId

  const [questions, setQuestions] = useState<Question[]>([])
  const [selectedIds, setSelectedIds] = useState<string[]>([])
  // Question List में 20 / 50 / 100 या सभी Questions दिखाने का विकल्प।
  const [currentPage, setCurrentPage] = useState(1)
  const [questionsPerPage, setQuestionsPerPage] = useState<number>(20)

  const [search, setSearch] = useState('')
  // Global Review Mode में शुरुआत Pending Questions से होगी
  const [reviewFilter, setReviewFilter] = useState<'all' | 'pending' | 'approved' | 'rejected'>(
    reviewMode ? 'pending' : 'all'
  )
  // Classification Filter: Legacy / अभी तक classify नहीं हुए प्रश्न भी अलग दिखेंगे।
  const [originFilter, setOriginFilter] = useState<'all' | 'pyq' | 'practice' | 'unclassified'>('all')
  const [activeFilter, setActiveFilter] = useState<'all' | 'active' | 'inactive'>('all')
  const [pendingDeleteQuestion, setPendingDeleteQuestion] = useState<Question | null>(null)

  // Global Review Queue में Subject और Topic के अनुसार अतिरिक्त Filtering
  const [reviewSubjects, setReviewSubjects] = useState<{ id: string; name: string }[]>([])
  const [reviewTopics, setReviewTopics] = useState<{ id: string; subject_id: string; name: string }[]>([])
  const [reviewSubjectId, setReviewSubjectId] = useState('')
  const [reviewTopicId, setReviewTopicId] = useState('')

  // Dashboard से Global Review Mode खुलने या बंद होने पर Filter बदलें

  const [loading, setLoading] = useState(false)
  const [importing, setImporting] = useState(false)
  const [classificationMigrationReady, setClassificationMigrationReady] = useState<boolean | null>(null)
  const [reviewing, setReviewing] = useState(false)

  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [importErrors, setImportErrors] = useState<ImportError[]>([])

  const [previewQuestion, setPreviewQuestion] = useState<Question | null>(null)
  // Manual Entry Modal को नियंत्रित करें।
  const [showManualForm, setShowManualForm] = useState(false)
  // Existing Question Edit Modal के लिए चुना हुआ Question ID।
  const [editQuestionId, setEditQuestionId] = useState<string | null>(null)

  // Iframe-safe in-app confirmation & input modals (replacing browser confirm/prompt)
  const [pendingImport, setPendingImport] = useState<{ rows: ImportRow[]; errorCount: number } | null>(null)
  const [pendingReject, setPendingReject] = useState<{ questionIds: string[]; closePreviewOnSuccess: boolean } | null>(null)
  const [rejectNote, setRejectNote] = useState('')
  const [rejectModalError, setRejectModalError] = useState('')
  const [showBulkMarksModal, setShowBulkMarksModal] = useState(false)
  const [bulkMarksInput, setBulkMarksInput] = useState('1')
  const [bulkNegativeInput, setBulkNegativeInput] = useState('0')
  const [bulkMarksError, setBulkMarksError] = useState('')

  // Global Question Bank में पहले Test Category, फिर उसके Test/Paper चुनें।
  const [bankCategory, setBankCategory] = useState<BankCategory | null>(null)
  const [bankTests, setBankTests] = useState<Array<{ id: string; title: string; title_hi: string | null; title_en: string | null; test_type: string | null; original_exam_name: string | null; original_exam_year: number | null; subject_id: string | null; topic_id: string | null }>>([])
  const [selectedBankTestId, setSelectedBankTestId] = useState<string | null>(null)
  const [bankTestsLoading, setBankTestsLoading] = useState(false)

  // Question Classification columns उपलब्ध हैं या नहीं, पहले जाँचें।
  useEffect(() => {
    if (reviewMode) return
    let isMounted = true
    async function checkClassificationMigration() {
      const { error: schemaError } = await supabase
        .from('questions')
        .select('id,question_origin,original_exam_name,original_exam_year')
        .limit(1)
      if (isMounted) setClassificationMigrationReady(!schemaError)
    }
    void checkClassificationMigration()
    return () => { isMounted = false }
  }, [reviewMode])

  // Review Queue के लिए सभी Subjects और Topics केवल Read-only लोड करें।
  useEffect(() => {
    if (!reviewMode) return

    let isMounted = true

    async function loadReviewCatalogue() {
      const [subjectResult, topicResult] = await Promise.all([
        supabase.from('subjects').select('id,name').order('name'),
        supabase.from('topics').select('id,subject_id,name').order('name'),
      ])

      if (!isMounted) return

      if (subjectResult.error || topicResult.error) {
        setError(
          subjectResult.error?.message ||
          topicResult.error?.message ||
          'Subject / Topic Catalogue लोड नहीं हो सका।',
        )
        return
      }

      setReviewSubjects(subjectResult.data || [])
      setReviewTopics(topicResult.data || [])
    }

    void loadReviewCatalogue()

    return () => {
      isMounted = false
    }
  }, [reviewMode])

  // Category के अनुसार बने Tests/Papers की सूची दिखाएँ।
  useEffect(() => {
    if (reviewMode || testId || importOnly || !bankCategory) return
    let active = true
    async function loadCategoryTests() {
      setBankTestsLoading(true)
      setError('')
      const types = bankCategory === 'pyq'
        ? ['pyq']
        : bankCategory === 'mcq'
          ? ['practice_test', 'mock_test', 'mixed_test']
          : bankCategory === 'subject_topic'
            ? ['topic_test']
            : bankCategory === 'current_affairs'
              ? ['current_affairs']
              : ['daily_quiz']
      const { data, error: testsError } = await supabase
        .from('tests')
        .select('id,title,title_hi,title_en,test_type,original_exam_name,original_exam_year,subject_id,topic_id')
        .in('test_type', types)
        .order('created_at', { ascending: false })
      if (!active) return
      if (testsError) {
        setError(testsError.message)
        setBankTests([])
      } else {
        setBankTests(data || [])
      }
      setBankTestsLoading(false)
    }
    const refreshWhenVisible = () => {
      if (document.visibilityState === 'visible') void loadCategoryTests()
    }
    void loadCategoryTests()
    // दूसरे Admin Screen से Test बनते ही Category List भी Live Update होगी।
    const testChanges = supabase
      .channel(`question-bank-tests-${bankCategory}`)
      .on('postgres_changes', { event: '*', schema: 'public', table: 'tests' }, () => {
        void loadCategoryTests()
      })
      .subscribe()
    window.addEventListener('focus', refreshWhenVisible)
    document.addEventListener('visibilitychange', refreshWhenVisible)
    return () => {
      active = false
      window.removeEventListener('focus', refreshWhenVisible)
      document.removeEventListener('visibilitychange', refreshWhenVisible)
      void supabase.removeChannel(testChanges)
    }
  }, [bankCategory, reviewMode, testId, importOnly])

  // ---------------------------------------------------
  // Questions + Options + Answers + Explanation + Source
  // + Quality Reviews एक साथ Load करें
  // ---------------------------------------------------

  const loadQuestions = useCallback(async () => {
    setLoading(true)
    setError('')

    try {
      // सभी Questions को 1000-1000 की Pages में लोड करेंगे।
      // इससे 5000 Questions की पुरानी Limit नहीं रहेगी।
      const rows: {
        id: string
        subject_id: string | null
        topic_id: string | null
        question_text: string
        question_text_hi: string | null
        question_text_en: string | null
        question_image_url: string | null
        question_type: string | null
        marks: number
        negative_marks: number
        sort_order: number
        is_active: boolean
      }[] = []

      const mappedTestId = testId || selectedBankTestId
      let mappedQuestionIds: string[] | null = null

      // चुने हुए Test के केवल mapped Questions लाएँ; पूरी Question Bank नहीं।
      if (!reviewMode && mappedTestId) {
        const { data: mappings, error: mappingError } = await supabase
          .from('test_questions')
          .select('question_id')
          .eq('test_id', mappedTestId)
        if (mappingError) throw mappingError
        mappedQuestionIds = (mappings || []).map(row => row.question_id)
        if (mappedQuestionIds.length === 0) {
          setQuestions([])
          setSelectedIds([])
          return
        }
      }

      let from = 0
      const pageSize = 1000

      while (true) {
        let pageQuery = supabase
          .from('questions')
          .select(`
            id,
            subject_id,
            topic_id,
            question_text,
            question_text_hi,
            question_text_en,
            question_image_url,
            question_type,
            marks,
            negative_marks,
            sort_order,
            is_active
          `)

        // चुने हुए Test की Mapping से केवल उसी के Questions दिखाएँ।
        if (!reviewMode && mappedQuestionIds) {
          pageQuery = pageQuery.in('id', mappedQuestionIds)
        }

        // केवल Global Bank में Subject / Topic से Filter करें।
        // Test Workspace में PYQ जैसे Multi-Subject Papers की पूरी Mapping दिखेगी।
        if (!reviewMode && !mappedTestId && subjectId) {
          pageQuery = pageQuery.eq('subject_id', subjectId)
        }

        if (!reviewMode && !mappedTestId && topicId) {
          pageQuery = pageQuery.eq('topic_id', topicId)
        }

        const { data: questionRows, error: questionError } =
          await pageQuery
            .order('sort_order')
            .range(from, from + pageSize - 1)

        if (questionError) throw questionError

        const pageRows = questionRows || []

        rows.push(...pageRows)

        // आखिरी Page मिलने पर Loop बंद करें।
        if (pageRows.length < pageSize) break

        from += pageSize
      }

      if (rows.length === 0) {
        setQuestions([])
        setSelectedIds([])
        return
      }

      const questionIds = rows.map(item => item.id)

      // Classification और सभी batches को एक साथ parallel में लोड करें
      const batches = splitIntoBatches(questionIds, QUERY_BATCH_SIZE)

      const [originResult, batchResults] = await Promise.all([
        supabase
          .from('questions')
          .select('id,question_origin,original_exam_name,original_exam_year')
          .in('id', questionIds),
        Promise.all(
          batches.map(async (batch) => {
            const [
              sourceResult,
              optionResult,
              answerResult,
              explanationResult,
              reviewResult,
              mappedTestsResult,
            ] = await Promise.all([
              supabase
                .from('question_sources')
                .select('question_id,source_name,source_title,source_url,source_page')
                .in('question_id', batch),

              supabase
                .from('question_options')
                .select('id,question_id,option_text,option_text_hi,option_text_en,sort_order')
                .in('question_id', batch)
                .order('sort_order'),

              supabase
                .from('question_answers')
                .select('question_id,correct_option_id')
                .in('question_id', batch),

              supabase
                .from('question_explanations')
                .select('question_id,explanation_text,explanation_text_hi,explanation_text_en')
                .in('question_id', batch),

              supabase
                .from('question_quality_reviews')
                .select(`
                  question_id,
                  review_status,
                  quality_score,
                  quality_issues,
                  review_note,
                  reviewed_by,
                  reviewed_at,
                  source_verified,
                  answer_verified,
                  fact_verified
                `)
                .in('question_id', batch),

              supabase
                .from('test_questions')
                .select('question_id,test_id')
                .in('question_id', batch),
            ])

            if (sourceResult.error) throw sourceResult.error
            if (optionResult.error) throw optionResult.error
            if (answerResult.error) throw answerResult.error
            if (explanationResult.error) throw explanationResult.error
            if (reviewResult.error) throw reviewResult.error

            return { sourceResult, optionResult, answerResult, explanationResult, reviewResult, mappedTestsResult }
          }),
        ),
      ])

      let originMap = new Map<string, {
        question_origin: 'pyq' | 'practice' | null
        original_exam_name: string | null
        original_exam_year: number | null
      }>()

      if (!originResult.error) {
        originMap = new Map(
          (originResult.data || []).map(item => [item.id, {
            question_origin: item.question_origin,
            original_exam_name: item.original_exam_name,
            original_exam_year: item.original_exam_year,
          }]),
        )
      } else {
        // Migration लागू न होने पर पुराने Columns से Question Bank चलता रहेगा।
        console.info('Question Origin columns are not available yet; showing legacy classification.')
      }

      const sourceRows: QuestionSource[] = []
      const optionRows: QuestionOption[] = []
      const answerRows: QuestionAnswer[] = []
      const explanationRows: QuestionExplanation[] = []
      const reviewRows: QualityReview[] = []
      const mappedTestRows: { question_id: string; test_id: string }[] = []

      for (const result of batchResults) {
        sourceRows.push(...((result.sourceResult.data || []) as QuestionSource[]))
        optionRows.push(...((result.optionResult.data || []) as QuestionOption[]))
        answerRows.push(...((result.answerResult.data || []) as QuestionAnswer[]))
        explanationRows.push(...((result.explanationResult.data || []) as QuestionExplanation[]))
        reviewRows.push(...((result.reviewResult.data || []) as QualityReview[]))
        if (!result.mappedTestsResult.error && result.mappedTestsResult.data) {
          mappedTestRows.push(...(result.mappedTestsResult.data as { question_id: string; test_id: string }[]))
        }
      }

      // Question जिस Test से जुड़ा है, उसके नाम का Map बनाएँ
      const testNamesMap = new Map<string, string[]>()
      const uniqueTestIds = [...new Set(mappedTestRows.map(item => item.test_id).filter(Boolean))]
      if (uniqueTestIds.length > 0) {
        const testTitleMap = new Map<string, string>()
        const testBatchResults = await Promise.all(
          splitIntoBatches(uniqueTestIds, QUERY_BATCH_SIZE).map(testBatch =>
            supabase
              .from('tests')
              .select('id,title')
              .in('id', testBatch),
          ),
        )
        for (const { data: testData, error: testError } of testBatchResults) {
          if (!testError && testData) {
            for (const testItem of testData as { id: string; title: string }[]) {
              if (testItem.title) testTitleMap.set(testItem.id, testItem.title)
            }
          }
        }
        for (const row of mappedTestRows) {
          const title = testTitleMap.get(row.test_id)
          if (!title) continue
          const existing = testNamesMap.get(row.question_id) ?? []
          if (!existing.includes(title)) {
            existing.push(title)
            testNamesMap.set(row.question_id, existing)
          }
        }
      }

      // Question ID के अनुसार Data Map करें
      const sourceMap = new Map(sourceRows.map(item => [item.question_id, item]))

      const optionsMap = new Map<string, QuestionOption[]>()

      optionRows.forEach(option => {
        const current = optionsMap.get(option.question_id) || []
        current.push(option)
        optionsMap.set(option.question_id, current)
      })

      const answerMap = new Map(
        answerRows.map(item => [item.question_id, item]),
      )

      const explanationMap = new Map(
        explanationRows.map(item => [item.question_id, item]),
      )

      const reviewMap = new Map(
        reviewRows.map(item => [item.question_id, item]),
      )

      // जिन पुराने Questions की Review Entry नहीं है,
      // उनके लिए Pending Review Record बनाएँ।
      const missingReviewRows = rows
        .filter(question => !reviewMap.has(question.id))
        .map(question => {
          const source = sourceMap.get(question.id)
          const options = optionsMap.get(question.id) || []
          const answer = answerMap.get(question.id)
          const explanation = explanationMap.get(question.id)

          const correctOptionExists = !!(
            answer &&
            options.some(option => option.id === answer.correct_option_id)
          )

          const quality = calculateQualityScore({
            questionHi: question.question_text_hi || '',
            questionEn: question.question_text_en || '',
            optionsCount: options.length,
            hasCorrectAnswer: correctOptionExists,
            hasExplanation: !!(
              explanation?.explanation_text_hi?.trim() ||
              explanation?.explanation_text_en?.trim() ||
              explanation?.explanation_text?.trim()
            ),
            sourceName: source?.source_name || '',
            sourceTitle: source?.source_title || '',
            sourceUrl: source?.source_url || '',
            marks: Number(question.marks),
            negativeMarks: Number(question.negative_marks),
          })

          return {
            question_id: question.id,
            review_status: 'pending' as ReviewStatus,
            quality_score: quality.score,
            quality_issues: quality.issues,
            review_note: null,
            reviewed_by: null,
            reviewed_at: null,

            // नया Question किसी Verification के बिना Pending रहेगा
            source_verified: false,
            answer_verified: false,
            fact_verified: false,
          }
        })

      if (missingReviewRows.length > 0) {
        // Existing Review को Overwrite नहीं करना है।
        const { error: createReviewError } = await supabase
          .from('question_quality_reviews')
          .upsert(missingReviewRows, {
            onConflict: 'question_id',
            ignoreDuplicates: true,
          })

        if (createReviewError) throw createReviewError
      }

      // Newly Created Review Records भी Load करें
      const finalReviewRows: QualityReview[] = [...reviewRows]

      if (missingReviewRows.length > 0) {
        const refreshBatches = splitIntoBatches(
          missingReviewRows.map(item => item.question_id),
          QUERY_BATCH_SIZE,
        )

        for (const batch of refreshBatches) {
          const { data, error: refreshError } = await supabase
            .from('question_quality_reviews')
            .select(`
              question_id,
              review_status,
              quality_score,
              quality_issues,
              review_note,
              reviewed_by,
              reviewed_at,
              source_verified,
              answer_verified,
              fact_verified
            `)
            .in('question_id', batch)

          if (refreshError) throw refreshError

          finalReviewRows.push(...((data || []) as QualityReview[]))
        }
      }

      const finalReviewMap = new Map(
        finalReviewRows.map(item => [item.question_id, item]),
      )

      const mergedQuestions: Question[] = rows.map(question => {
        const source = sourceMap.get(question.id)
        const options = optionsMap.get(question.id) || []
        const answer = answerMap.get(question.id)
        const explanation = explanationMap.get(question.id)
        const review = finalReviewMap.get(question.id)

        const correctOptionExists = !!(
          answer &&
          options.some(option => option.id === answer.correct_option_id)
        )

        const quality = calculateQualityScore({
          questionHi: question.question_text_hi || '',
          questionEn: question.question_text_en || '',
          optionsCount: options.length,
          hasCorrectAnswer: correctOptionExists,
          hasExplanation: !!(
            explanation?.explanation_text_hi?.trim() ||
            explanation?.explanation_text_en?.trim() ||
            explanation?.explanation_text?.trim()
          ),
          sourceName: source?.source_name || '',
          sourceTitle: source?.source_title || '',
          sourceUrl: source?.source_url || '',
          marks: Number(question.marks),
          negativeMarks: Number(question.negative_marks),
        })

        const rawIssues = review?.quality_issues
        const savedIssues = Array.isArray(rawIssues)
          ? rawIssues.filter((item): item is string => typeof item === 'string')
          : quality.issues

        const origin = originMap.get(question.id)

        return {
          ...question,
          question_origin: origin?.question_origin ?? null,
          original_exam_name: origin?.original_exam_name ?? null,
          original_exam_year: origin?.original_exam_year ?? null,
          mapped_test_names: testNamesMap.get(question.id) ?? [],
          source_name: source?.source_name || null,
          source_title: source?.source_title || null,
          source_url: source?.source_url || null,
          source_page: source?.source_page || null,

          review_status: review?.review_status ?? 'pending',
          quality_score: review?.quality_score ?? 0,
          quality_issues: savedIssues,
          // Review Note और Admin Review की जानकारी
          review_note: review?.review_note ?? null,
          reviewed_by: review?.reviewed_by ?? null,
          reviewed_at: review?.reviewed_at ?? null,

          // तीनों Verification का default false रहेगा
          source_verified: review?.source_verified ?? false,
          answer_verified: review?.answer_verified ?? false,
          fact_verified: review?.fact_verified ?? false,
      
          options_count: options.length,
          has_correct_answer: correctOptionExists,
          has_explanation: !!(
            explanation?.explanation_text_hi?.trim() ||
            explanation?.explanation_text_en?.trim() ||
            explanation?.explanation_text?.trim()
          ),
        }
      })

      setQuestions(mergedQuestions)
      setSelectedIds([])
    } catch (err) {
      setError(
        err instanceof Error ? err.message : 'Questions Load नहीं हुए।',
      )
      setQuestions([])    } finally {
      setLoading(false)
    }
  }, [testId, subjectId, topicId, reviewMode, selectedBankTestId])

  useEffect(() => {
    let active = true
    Promise.resolve().then(() => {
      if (!active) return
      // Global Question Bank में Category और Test चुने बिना पूरी Database List न खींचें।
      if (!reviewMode && !testId && !importOnly && !selectedBankTestId) {
        setQuestions([])
        setSelectedIds([])
        return
      }
      void loadQuestions()
    })
    return () => { active = false }
  }, [loadQuestions, reviewMode, testId, importOnly, selectedBankTestId])

  // ---------------------------------------------------
  // CSV File Validation और Duplicate Detection
  // ---------------------------------------------------

  async function handleCSVFile(file?: File) {
    // Global Review Mode में CSV Import की अनुमति नहीं है
    if (!file || reviewMode) return

    setImportErrors([])
    setMessage('')
    setError('')

    if (!(testId || selectedBankTestId)) {
      setError('CSV Import से पहले Question Bank में कोई Test चुनें।')
      return
    }

    if (!file.name.toLowerCase().endsWith('.csv')) {
      setError('केवल CSV File Upload करें।')
      return
    }

    try {
      // Subject/Topic वैकल्पिक हैं; बिना Subject वाले Test में भी CSV Import हो सकेगा।
      const content = await file.text()
      const parsed = parseCSV(content)

      if (parsed.length < 2) {
        throw new Error('CSV में कोई Question Data नहीं मिला।')
      }

      const headers = parsed[0].map(header => header.trim().toLowerCase())

      const missingHeaders = CSV_HEADERS.filter(
        header => !headers.includes(header),
      )

      if (missingHeaders.length > 0) {
        throw new Error(
          `CSV में ये Columns नहीं हैं: ${missingHeaders.join(', ')}`,
        )
      }

      const importedRows: ImportRow[] = parsed.slice(1).map(row => {
        const record: Record<string, string> = {}

        headers.forEach((header, index) => {
          record[header] = row[index] ?? ''
        })

        return record as unknown as ImportRow
      })

      const validationErrors: ImportError[] = []
      const validRows: ImportRow[] = []

      importedRows.forEach((item, index) => {
        const rowNumber = index + 2

        // हर Question में Hindi और English दोनों अनिवार्य हैं
        if (!item.question_hi.trim() || !item.question_en.trim()) {
          validationErrors.push({
            row: rowNumber,
            message: 'Hindi और English दोनों Question Text अनिवार्य हैं।',
          })
          return
        }

        const optionKeys = [
          ['option_a_hi', 'option_a_en'],
          ['option_b_hi', 'option_b_en'],
          ['option_c_hi', 'option_c_en'],
          ['option_d_hi', 'option_d_en'],
        ] as const

        // चारों Options में Hindi और English दोनों अनिवार्य हैं
        const invalidOption = optionKeys.some(
          keys =>
            !item[keys[0]].trim() ||
            !item[keys[1]].trim(),
        )

        if (invalidOption) {
          validationErrors.push({
            row: rowNumber,
            message: 'चारों Options के Hindi और English Text दोनों अनिवार्य हैं।',
          })
          return
        }

        const correctOption = item.correct_option.trim().toUpperCase()

        if (!['A', 'B', 'C', 'D'].includes(correctOption)) {
          validationErrors.push({
            row: rowNumber,
            message: 'Correct Option केवल A, B, C या D होना चाहिए।',
          })
          return
        }

        const marksValue = Number(item.marks || 1)
        const negativeValue = Number(item.negative_marks || 0)
        const orderValue = Number(item.sort_order || 0)

        if (
          !Number.isFinite(marksValue) ||
          !Number.isFinite(negativeValue) ||
          !Number.isFinite(orderValue) ||
          marksValue <= 0 ||
          negativeValue < 0 ||
          orderValue < 0 ||
          negativeValue > marksValue
        ) {
          validationErrors.push({
            row: rowNumber,
            message: 'Marks सही और 0 से अधिक होने चाहिए। Negative Marks, Marks से अधिक नहीं हो सकते।',
          })
          return
        }

        // Question Origin स्पष्ट होना चाहिए; PYQ के साथ मूल परीक्षा और वर्ष भी जरूरी हैं।
        const questionOrigin = item.question_origin.trim().toLowerCase()
        const originalExamYear = Number(item.original_exam_year)

        if (!['pyq', 'practice'].includes(questionOrigin)) {
          validationErrors.push({
            row: rowNumber,
            message: 'question_origin में केवल pyq या practice लिखें।',
          })
          return
        }

        // PYQ का Exam Name और Year वैकल्पिक हैं; Year भरा हो तो सही होना चाहिए।
        if (
          questionOrigin === 'pyq' &&
          item.original_exam_year.trim() &&
          (!Number.isInteger(originalExamYear) ||
            originalExamYear < 1900 ||
            originalExamYear > new Date().getFullYear())
        ) {
          validationErrors.push({
            row: rowNumber,
            message: 'PYQ का Exam Year वैकल्पिक है; भरने पर 1900 से वर्तमान वर्ष तक सही Year दें।',
          })
          return
        }

        // Practice प्रश्न में PYQ metadata नहीं होना चाहिए, ताकि गलत Original Exam न दिखे।
        if (
          questionOrigin === 'practice' &&
          (item.original_exam_name.trim() || item.original_exam_year.trim())
        ) {
          validationErrors.push({
            row: rowNumber,
            message: 'Practice प्रश्न में Original Exam Name और Year खाली रखें।',
          })
          return
        }

        // Source Details वैकल्पिक हैं; URL दिया हो तभी validate करें।
        if (item.source_url?.trim() && !isValidHttpUrl(item.source_url)) {
          validationErrors.push({
            row: rowNumber,
            message: 'Source URL सही HTTP या HTTPS Link होना चाहिए।',
          })
          return
        }

        validRows.push(item)
      })

      if (validRows.length === 0) {
        setImportErrors(validationErrors)
        setError('Import करने योग्य कोई Valid Question नहीं मिला।')
        return
      }

      // Existing Questions को छोटे Batches में पढ़ें
      const existingData: {
        question_text: string
        question_text_hi: string | null
        question_text_en: string | null
      }[] = []

      let from = 0
      const batchSize = 1000

      while (true) {
        const { data, error: existingError } = await supabase
          .from('questions')
          .select('question_text,question_text_hi,question_text_en')
          .range(from, from + batchSize - 1)

        if (existingError) throw existingError

        const batch = data || []
        existingData.push(...batch)

        if (batch.length < batchSize) break

        from += batchSize
      }

      const existingSet = new Set<string>()

      existingData.forEach(item => {
        const hi = normalizeQuestion(
          item.question_text_hi || item.question_text || '',
        )
        const en = normalizeQuestion(item.question_text_en || '')

        if (hi) existingSet.add(hi)
        if (en) existingSet.add(en)
      })

      // CSV File के अंदर भी Duplicate पहचानें
      const seenInFile = new Set<string>()
      const uniqueRows: ImportRow[] = []

      validRows.forEach(item => {
        const hi = normalizeQuestion(item.question_hi)
        const en = normalizeQuestion(item.question_en)

        const isDuplicate =
          (hi && (existingSet.has(hi) || seenInFile.has(hi))) ||
          (en && (existingSet.has(en) || seenInFile.has(en)))

        if (isDuplicate) {
          validationErrors.push({
            row: importedRows.indexOf(item) + 2,
            message: 'Duplicate Question मिला, इसे Skip किया गया।',
          })
          return
        }

        if (hi) seenInFile.add(hi)
        if (en) seenInFile.add(en)

        uniqueRows.push(item)
      })

      setImportErrors(validationErrors)

      if (uniqueRows.length === 0) {
        setMessage('सभी Valid Questions Duplicate थे। कोई नया Question Import नहीं हुआ।')
        return
      }

      setPendingImport({
        rows: uniqueRows,
        errorCount: validationErrors.length,
      })
    } catch (err) {
      setError(
        err instanceof Error ? err.message : 'CSV File पढ़ने में समस्या हुई।',
      )
    } finally {
      if (fileInputRef.current) {
        fileInputRef.current.value = ''
      }
    }
  }

  // ---------------------------------------------------
  // Questions Import
  // ---------------------------------------------------

  async function importQuestions(rows: ImportRow[]) {
  // Global Review Mode में किसी Question का Import नहीं होगा
  if (reviewMode) {
    setError('Review Mode में Question Import उपलब्ध नहीं है।')
    return
  }

  const activeTestId = testId || selectedBankTestId
  if (!activeTestId) {
    setError('पहले कोई Test चुनें, ताकि Questions उसी Test से जुड़ें।')
    return
  }

  setImporting(true)
    setError('')
    setMessage('')

    let successCount = 0
    const failedRows: ImportError[] = []
    let nextTestOrder = 1

    try {
      // Existing Test Mapping का अगला Sort Order निकालें।
      if (activeTestId) {
        const { data: lastMapping, error: mappingLoadError } = await supabase
          .from('test_questions')
          .select('sort_order')
          .eq('test_id', activeTestId)
          .order('sort_order', { ascending: false })
          .limit(1)
          .maybeSingle()
        if (mappingLoadError) throw mappingLoadError
        nextTestOrder = Number(lastMapping?.sort_order ?? 0) + 1
      }
      for (let index = 0; index < rows.length; index++) {
        let createdQuestionId: string | null = null
        const item = rows[index]

        try {
          // Main Question Insert करें
          const { data: question, error: questionError } = await supabase
            .from('questions')
            .insert({
              subject_id: effectiveSubjectId || null,
              topic_id: effectiveTopicId || null,
              question_text: item.question_hi.trim() || item.question_en.trim(),
              question_text_hi: item.question_hi.trim() || null,
              question_text_en: item.question_en.trim() || null,
              question_type: 'single_choice',
              // Question का Origin, Question Format से अलग सुरक्षित रखें।
              question_origin: item.question_origin.trim().toLowerCase(),
              original_exam_name:
                item.question_origin.trim().toLowerCase() === 'pyq' && item.original_exam_name.trim()
                  ? item.original_exam_name.trim()
                  : null,
              original_exam_year:
                item.question_origin.trim().toLowerCase() === 'pyq' && item.original_exam_year.trim()
                  ? Number(item.original_exam_year)
                  : null,
              marks: Number(item.marks || 1),
              negative_marks: Number(item.negative_marks || 0),
              sort_order: Number(item.sort_order || index + 1),
              is_active: true,
            })
            .select('id')
            .single()

          if (questionError) throw questionError

          createdQuestionId = question.id

          // यदि Test Builder के अंदर Import हो रहा है, तो Question को Mapping से जोड़ें।
          // Question स्वयं Question Bank में स्वतंत्र Record रहता है।
          if (activeTestId) {
            const { error: mappingError } = await supabase
              .from('test_questions')
              .upsert({
                test_id: activeTestId,
                question_id: question.id,
                sort_order: nextTestOrder++,
                marks: Number(item.marks || 1),
                negative_marks: Number(item.negative_marks || 0),
              }, { onConflict: 'test_id,question_id' })

            if (mappingError) throw mappingError
          }

          // Source Metadata वैकल्पिक है; details मिलने पर ही save करें।
          const hasSourceDetails = Boolean(item.source_name?.trim() || item.source_title?.trim() || item.source_url?.trim() || item.source_page?.trim())
          if (hasSourceDetails) {
            const { error: sourceError } = await supabase.from('question_sources').insert({
              question_id: question.id,
              source_name: item.source_name.trim(),
              source_title: item.source_title.trim(),
              source_url: item.source_url.trim(),
              source_page: item.source_page.trim() || null,
            })
            if (sourceError) throw sourceError
          }

          // चारों Options तैयार करें
          const optionDefinitions = [
            ['option_a_hi', 'option_a_en'],
            ['option_b_hi', 'option_b_en'],
            ['option_c_hi', 'option_c_en'],
            ['option_d_hi', 'option_d_en'],
          ] as const

          const optionRows = optionDefinitions.map((keys, optionIndex) => ({
            question_id: question.id,
            option_text:
              item[keys[0]].trim() || item[keys[1]].trim(),
            option_text_hi: item[keys[0]].trim() || null,
            option_text_en: item[keys[1]].trim() || null,
            sort_order: optionIndex + 1,
          }))

          // Insert के बाद ID के साथ sort_order भी प्राप्त करें
          const { data: savedOptions, error: optionError } = await supabase
            .from('question_options')
            .insert(optionRows)
            .select('id,sort_order')

          if (optionError) throw optionError

          if (!savedOptions || savedOptions.length !== 4) {
            throw new Error(
              `चार Options सेव नहीं हुए। Saved Options: ${savedOptions?.length ?? 0}`,
            )
          }

          // Correct Answer को sort_order से Match करें।
          // Database से लौटे Array के क्रम पर निर्भर नहीं रहेंगे।
          const correctIndex =
            item.correct_option.trim().toUpperCase().charCodeAt(0) - 65

          const correctOption = savedOptions.find(
            option => option.sort_order === correctIndex + 1,
          )

          if (!correctOption) {
            throw new Error('Correct Option की ID नहीं मिली।')
          }

          const { error: answerError } = await supabase
            .from('question_answers')
            .insert({
              question_id: question.id,
              correct_option_id: correctOption.id,
            })

          if (answerError) throw answerError

          // Explanation वैकल्पिक है
          if (
            item.explanation_hi.trim() ||
            item.explanation_en.trim()
          ) {
            const { error: explanationError } = await supabase
              .from('question_explanations')
              .insert({
                question_id: question.id,
                explanation_text:
                  item.explanation_hi.trim() || item.explanation_en.trim(),
                explanation_text_hi: item.explanation_hi.trim() || null,
                explanation_text_en: item.explanation_en.trim() || null,
              })

            if (explanationError) throw explanationError
          }

          // हर नया Question पहले Pending Review में रहेगा
          const quality = calculateQualityScore({            questionHi: item.question_hi,
            questionEn: item.question_en,
            optionsCount: 4,
            hasCorrectAnswer: true,
            hasExplanation: !!(
              item.explanation_hi.trim() ||
              item.explanation_en.trim()
            ),
            sourceName: item.source_name,
            sourceTitle: item.source_title,
            sourceUrl: item.source_url,
            marks: Number(item.marks || 1),
            negativeMarks: Number(item.negative_marks || 0),
          })

          // Trigger पहले से Review Row बना चुका हो तो उसे सुरक्षित रूप से update करें
          const { error: reviewError } = await supabase
            .from('question_quality_reviews')
            .upsert(
              {
                question_id: question.id,
                review_status: 'pending',
                quality_score: quality.score,
                quality_issues: quality.issues,

                // नया Question हमेशा तीनों Verification के बिना Pending रहेगा
                source_verified: false,
                answer_verified: false,
                fact_verified: false,

                review_note: null,
                reviewed_by: null,
                reviewed_at: null,
              },
              {
                onConflict: 'question_id',
              }
            )

          if (reviewError) throw reviewError

          successCount++
        } catch (err) {
          // Import Fail होने पर इसी Question का अधूरा Data साफ करें
          if (createdQuestionId) {
            const cleanupResults = await Promise.all([
              // Question Delete करने से पहले Test Mapping हटाएँ (FK: ON DELETE RESTRICT)।
              supabase
                .from('test_questions')
                .delete()
                .eq('question_id', createdQuestionId),

              supabase
                .from('question_quality_reviews')
                .delete()
                .eq('question_id', createdQuestionId),

              supabase
                .from('question_sources')
                .delete()
                .eq('question_id', createdQuestionId),

              supabase
                .from('question_answers')
                .delete()
                .eq('question_id', createdQuestionId),

              supabase
                .from('question_explanations')
                .delete()
                .eq('question_id', createdQuestionId),

              supabase
                .from('question_options')
                .delete()
                .eq('question_id', createdQuestionId),
            ])

            const cleanupError = cleanupResults.find(result => result.error)

            // पहले सभी Child Records सफलतापूर्वक Delete होने चाहिए।
            if (!cleanupError) {
              const { error: questionDeleteError } = await supabase
                .from('questions')
                .delete()
                .eq('id', createdQuestionId)

              if (questionDeleteError) {
                // ON DELETE RESTRICT के कारण Delete Block हो सकता है।
                // Error को छिपाने के बजाय Console में दर्ज करें।
                console.error(
                  'Main Question Cleanup Error:',
                  questionDeleteError,
                )

                failedRows.push({
                  row: index + 2,
                  message:
                    `${err instanceof Error ? err.message : 'Import Failed'} ` +
                    `Cleanup भी पूरा नहीं हुआ: ${questionDeleteError.message}`,
                })

                continue
              }
            } else {
              console.error(
                'Question Import Cleanup Error:',
                cleanupError.error,
              )
            }
          }

          failedRows.push({
            row: index + 2,
            message: err instanceof Error ? err.message : 'Import Failed',
          })
        }
      }

      setImportErrors(previous => [...previous, ...failedRows])

      setMessage(
        `${successCount} Questions सफलतापूर्वक Import हुए। ` +
        `${failedRows.length} Questions Import नहीं हो पाए।`,
      )

      await loadQuestions()
      onComplete()
    } finally {
      setImporting(false)
    }
  }

  // ---------------------------------------------------
  // Admin Review: Verified Approve / Reject
  // ---------------------------------------------------

  // एक बार में अधिकतम 10 Questions की completeness validation और automatic approval।
  async function autoVerifySelectedQuestions() {
    if (selectedIds.length === 0) {
      setError('पहले अधिकतम 10 Questions Select करें।')
      return
    }
    if (selectedIds.length > 10) {
      setError('एक बार में अधिकतम 10 Questions ही Verify हो सकते हैं। 10-10 के Batch में करें।')
      return
    }
    if (reviewing || loading || importing) return

    const selectedQuestions = questions.filter(question => selectedIds.includes(question.id))
    if (selectedQuestions.length !== selectedIds.length) {
      setError('कुछ Questions वर्तमान List में उपलब्ध नहीं हैं। Refresh करें।')
      return
    }

    setReviewing(true)
    setError('')
    setMessage('')

    try {
      const { data: authData, error: authError } = await supabase.auth.getUser()
      if (authError) throw authError
      if (!authData.user) throw new Error('Admin Session उपलब्ध नहीं है। दोबारा Login करें।')

      const ids = selectedQuestions.map(question => question.id)
      const [optionsResult, answersResult] = await Promise.all([
        supabase
          .from('question_options')
          .select('id,question_id,option_text_hi,option_text_en')
          .in('question_id', ids),
        supabase
          .from('question_answers')
          .select('question_id,correct_option_id')
          .in('question_id', ids),
      ])
      if (optionsResult.error) throw optionsResult.error
      if (answersResult.error) throw answersResult.error

      const issues: string[] = []
      const optionRows = optionsResult.data || []
      const answerRows = answersResult.data || []

      for (const question of selectedQuestions) {
        const options = optionRows.filter(option => option.question_id === question.id)
        const answer = answerRows.find(row => row.question_id === question.id)
        const marks = Number(question.marks)
        const negativeMarks = Number(question.negative_marks)
        const validOptions = options.length === 4 && options.every(option =>
          Boolean(option.option_text_hi?.trim() && option.option_text_en?.trim())
        )
        const validAnswer = Boolean(answer && options.some(option => option.id === answer.correct_option_id))
        const validMarks = Number.isFinite(marks) && marks > 0 &&
          Number.isFinite(negativeMarks) && negativeMarks >= 0 && negativeMarks <= marks

        const missing: string[] = []
        if (!question.question_text_hi?.trim()) missing.push('Hindi Question')
        if (!question.question_text_en?.trim()) missing.push('English Question')
        if (!validOptions) missing.push('चारों bilingual Options')
        if (!validAnswer) missing.push('Correct Answer')
        if (!validMarks) missing.push('Marks')
        if (!question.is_active) missing.push('Active status')
        if (missing.length) issues.push(`Q ${question.sort_order || question.id.slice(0, 6)}: ${missing.join(', ')}`)
      }

      if (issues.length) {
        throw new Error('कुछ Questions की जानकारी अधूरी है:\n' + issues.join('\n'))
      }

      const now = new Date().toISOString()
      const reviewRows = selectedQuestions.map(question => {
        const quality = calculateQualityScore({
          questionHi: question.question_text_hi || '',
          questionEn: question.question_text_en || '',
          optionsCount: 4,
          hasCorrectAnswer: true,
          hasExplanation: question.has_explanation,
          sourceName: question.source_name || '',
          sourceTitle: question.source_title || '',
          sourceUrl: question.source_url || '',
          marks: Number(question.marks),
          negativeMarks: Number(question.negative_marks),
        })
        return {
          question_id: question.id,
          review_status: 'pending' as ReviewStatus,
          quality_score: quality.score,
          quality_issues: quality.issues,
          review_note: 'Automatically approved after required question fields passed batch validation.',
          reviewed_by: null,
          reviewed_at: null,
          source_verified: true,
          answer_verified: true,
          fact_verified: true,
          updated_at: now,
        }
      })

      // पहले flags Pending status में Save करें, फिर Trigger के लिए अलग Approval UPDATE।
      const { error: saveError } = await supabase
        .from('question_quality_reviews')
        .upsert(reviewRows, { onConflict: 'question_id' })
      if (saveError) throw saveError

      const { error: approveError } = await supabase
        .from('question_quality_reviews')
        .update({
          review_status: 'approved',
          review_note: 'Automatically approved after required question fields passed batch validation.',
          reviewed_by: authData.user.id,
          reviewed_at: now,
          updated_at: now,
        })
        .in('question_id', ids)
      if (approveError) throw approveError

      setQuestions(current => current.map(question => ids.includes(question.id)
        ? {
            ...question,
            review_status: 'approved',
            review_note: 'Automatically approved after required question fields passed batch validation.',
            reviewed_by: authData.user.id,
            reviewed_at: now,
            source_verified: true,
            answer_verified: true,
            fact_verified: true,
          }
        : question))
      setSelectedIds([])
      setMessage(`${ids.length} Questions की automatic validation सफल हुई और वे Approved हो गए।`)
      onComplete()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Bulk Verification पूरी नहीं हुई।')
    } finally {
      setReviewing(false)
    }
  }

  async function updateQuestionReview(
    questionIds: string[],
    reviewStatus: ReviewStatus,
    verification?: ReviewVerification,
    explicitReviewNote?: string,
  ): Promise<boolean> {
    if (questionIds.length === 0) {
      setError('पहले Question Select करें।')
      return false
    }

    if (reviewing || loading || importing) return false

    // Approval में single Preview के unsaved flags या Bulk के persisted flags इस्तेमाल होंगे।
    // हर Question के तीनों flags true होना अनिवार्य है।
    if (reviewStatus === 'approved') {
      const selectedForApproval = questions.filter(question => questionIds.includes(question.id))
      if (selectedForApproval.length !== questionIds.length) {
        setError('कुछ Questions वर्तमान List में उपलब्ध नहीं हैं। Refresh करें।')
        return false
      }
      const incomplete = selectedForApproval.filter(question => {
        const flags = questionIds.length === 1 && verification ? verification : question
        return !flags.source_verified || !flags.answer_verified || !flags.fact_verified
      })
      if (incomplete.length > 0) {
        setError(`${incomplete.length} Question में Verification अधूरी है। पहले तीनों flags Save करें।`)
        return false
      }
    }

    // Rejection के लिए in-app modal से कारण और पुष्टि लें।
    if (reviewStatus === 'rejected' && explicitReviewNote === undefined) {
      setRejectNote('')
      setRejectModalError('')
      setPendingReject({
        questionIds,
        closePreviewOnSuccess: Boolean(
          previewQuestion &&
            questionIds.length === 1 &&
            questionIds[0] === previewQuestion.id,
        ),
      })
      return false
    }

    const reviewNote =
      reviewStatus === 'rejected' ? (explicitReviewNote ?? '').trim() : ''

    if (reviewStatus === 'rejected' && !reviewNote) {
      setError('Rejected Question के लिए Rejection Note अनिवार्य है।')
      return false
    }

    const actionText =
      reviewStatus === 'approved' ? 'Approve' : 'Reject'

    setReviewing(true)
    setError('')
    setMessage('')

    try {
      const {
        data: { user },
        error: userError,
      } = await supabase.auth.getUser()

      if (userError) throw userError

      if (!user) {
        throw new Error('Admin Session उपलब्ध नहीं है। दोबारा Login करें।')
      }

      const selectedQuestions = questions.filter(question =>
        questionIds.includes(question.id),
      )

      if (selectedQuestions.length !== questionIds.length) {
        throw new Error('कुछ Questions वर्तमान List में उपलब्ध नहीं हैं। Refresh करें।')
      }

      const now = new Date().toISOString()

      const reviewRows = selectedQuestions.map(question => {
        const flags = questionIds.length === 1 && verification ? verification : question
        return {
          question_id: question.id,
          review_status: reviewStatus,
          quality_score: question.quality_score,
          quality_issues: question.quality_issues,
          review_note: reviewNote.trim() || null,
          reviewed_by: user.id,
          reviewed_at: now,
          updated_at: now,
          // Bulk में पहले से database में Save किए गए flags ही उपयोग होंगे।
          source_verified: reviewStatus === 'approved' ? flags.source_verified : question.source_verified,
          answer_verified: reviewStatus === 'approved' ? flags.answer_verified : question.answer_verified,
          fact_verified: reviewStatus === 'approved' ? flags.fact_verified : question.fact_verified,
        }
      })

      const { error: reviewError } = await supabase
        .from('question_quality_reviews')
        .upsert(reviewRows, {
          onConflict: 'question_id',
        })

      if (reviewError) throw reviewError

      setMessage(
        `${selectedQuestions.length} Questions सफलतापूर्वक ${actionText} हो गए।`,
      )

      // पूरी Question List दोबारा Fetch करने के बजाय UI में उसी Row को Update करें।
      // इससे Approval के बाद अनावश्यक कई Database Queries नहीं चलेंगी।
      setQuestions(current =>
        current.map(question => {
          if (!questionIds.includes(question.id)) return question
          const flags = questionIds.length === 1 && verification ? verification : question
          return {
            ...question,
            review_status: reviewStatus,
            review_note: reviewNote.trim() || null,
            reviewed_by: user.id,
            reviewed_at: now,
            source_verified: reviewStatus === 'approved' ? flags.source_verified : question.source_verified,
            answer_verified: reviewStatus === 'approved' ? flags.answer_verified : question.answer_verified,
            fact_verified: reviewStatus === 'approved' ? flags.fact_verified : question.fact_verified,
          }
        }),
      )
      setSelectedIds([])
      onComplete()

      // Review Database में सफलतापूर्वक Save हुआ।
      return true
    } catch (err) {
      setError(
        err instanceof Error ? err.message : 'Review Update नहीं हुआ।',
      )

      // Review असफल रहा, इसलिए Modal बंद नहीं होना चाहिए।
      return false
    } finally {
      setReviewing(false)
    }
  }


  async function updateQuestionActiveStatus(ids: string[], isActive: boolean) {
    if (reviewMode || ids.length === 0 || loading || importing || reviewing) return
    setLoading(true)
    setError('')
    setMessage('')
    try {
      const { error: updateError } = await supabase
        .from('questions')
        .update({ is_active: isActive, updated_at: new Date().toISOString() })
        .in('id', ids)
      if (updateError) throw updateError
      setQuestions(current => current.map(question =>
        ids.includes(question.id) ? { ...question, is_active: isActive } : question
      ))
      setSelectedIds([])
      setMessage(`${ids.length} Question(s) ${isActive ? 'Active' : 'Deactive'} कर दिए गए।`)
      onComplete()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Question Status Update नहीं हुआ।')
    } finally {
      setLoading(false)
    }
  }

  async function confirmDeleteQuestion() {
    const question = pendingDeleteQuestion
    if (!question || loading || importing || reviewing) return
    setLoading(true)
    setError('')
    setMessage('')
    try {
      const { data: mappings, error: mappingError } = await supabase
        .from('test_questions')
        .select('question_id')
        .eq('question_id', question.id)
        .limit(1)
      if (mappingError) throw mappingError

      if ((mappings?.length ?? 0) > 0) {
        const { error: deactivateError } = await supabase
          .from('questions')
          .update({ is_active: false, updated_at: new Date().toISOString() })
          .eq('id', question.id)
        if (deactivateError) throw deactivateError
        setQuestions(current => current.map(item =>
          item.id === question.id ? { ...item, is_active: false } : item
        ))
        setMessage('यह Question Test से जुड़ा है। पुराने Test/Results सुरक्षित रखने के लिए इसे Delete करने के बजाय Deactive किया गया।')
      } else {
        const { error: deleteError } = await supabase
          .from('questions')
          .delete()
          .eq('id', question.id)
        if (deleteError) throw deleteError
        setQuestions(current => current.filter(item => item.id !== question.id))
        setSelectedIds(current => current.filter(id => id !== question.id))
        setMessage('Question स्थायी रूप से Delete कर दिया गया।')
      }
      setPendingDeleteQuestion(null)
      onComplete()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Question Delete नहीं हुआ। Database संबंध होने पर Question को Deactive करें।')
    } finally {
      setLoading(false)
    }
  }

  // ---------------------------------------------------
  // Bulk Marks Update
  // ---------------------------------------------------
  
  
  function bulkUpdateMarks() {
    // Global Review Mode में Marks बदलने की अनुमति नहीं
    if (reviewMode) {
      setError('Global Review Mode में Bulk Marks Update उपलब्ध नहीं है।')
      return
    }

    // कोई Question Select नहीं है तो आगे न बढ़ें
    if (selectedIds.length === 0) {
      setError('पहले Questions Select करें।')
      return
    }

    // पहले चुने गए Question के वर्तमान Marks को नए Update का Default रखें।
    const firstSelectedQuestion = questions.find(question => selectedIds.includes(question.id))
    setBulkMarksInput(String(firstSelectedQuestion?.marks ?? 1))
    setBulkNegativeInput(String(firstSelectedQuestion?.negative_marks ?? 0))
    setBulkMarksError('')
    setShowBulkMarksModal(true)
  }

  async function confirmBulkUpdateMarks() {
    const marksNumber = Number(bulkMarksInput)
    const negativeNumber = Number(bulkNegativeInput)

    if (
      !Number.isFinite(marksNumber) ||
      !Number.isFinite(negativeNumber) ||
      marksNumber <= 0 ||
      negativeNumber < 0 ||
      negativeNumber > marksNumber
    ) {
      setBulkMarksError('Marks 0 से अधिक होने चाहिए और Negative Marks, Marks से अधिक नहीं हो सकते।')
      return
    }

    setShowBulkMarksModal(false)
    setBulkMarksError('')
    setLoading(true)
    setError('')
    setMessage('')

    try {
      const { error: marksError } = await supabase
        .from('questions')
        .update({
          marks: marksNumber,
          negative_marks: negativeNumber,
          updated_at: new Date().toISOString(),
        })
        .in('id', selectedIds)

      if (marksError) throw marksError

      // Question Bank के Marks बदलने पर सभी जुड़े Tests की Mapping भी Update करें।
      // Student Test की Grading test_questions.marks / negative_marks से होती है।
      const { error: mappingMarksError } = await supabase
        .from('test_questions')
        .update({
          marks: marksNumber,
          negative_marks: negativeNumber,
        })
        .in('question_id', selectedIds)

      if (mappingMarksError) throw mappingMarksError

      // Marks बदलने पर पुरानी Approval अमान्य होगी
      const { error: resetError } = await supabase
        .from('question_quality_reviews')
        .update({
          review_status: 'pending',
          review_note: null,
          reviewed_by: null,
          reviewed_at: null,
          updated_at: new Date().toISOString(),
        })
        .in('question_id', selectedIds)
      if (resetError) throw resetError

      setMessage(
        'Marks Update हो गए। संबंधित Questions दोबारा Pending Review में हैं।',
      )

      setSelectedIds([])
      await loadQuestions()
      onComplete()

    } catch (err) {
      setError(
        err instanceof Error ? err.message : 'Marks Update नहीं हुए।',
      )
    } finally {
      setLoading(false)
    }
  }


  // ---------------------------------------------------
  // Search + Filters
  // ---------------------------------------------------

  // चुने हुए Question Bank प्रश्नों को वर्तमान Test से Mapping के जरिए जोड़ें।
  async function addSelectedQuestionsToTest() {
    if (!testId || selectedIds.length === 0) return
    setImporting(true)
    setError('')
    setMessage('')
    try {
      const { data: existingRows, error: existingError } = await supabase
        .from('test_questions')
        .select('question_id,sort_order')
        .eq('test_id', testId)
        .order('sort_order', { ascending: false })
      if (existingError) throw existingError

      const existingIds = new Set((existingRows || []).map(row => row.question_id))
      const nextOrder = (existingRows?.[0]?.sort_order ?? 0) + 1
      const rowsToAdd = questions
        .filter(question => selectedIds.includes(question.id) && !existingIds.has(question.id))
        .map((question, index) => ({
          test_id: testId,
          question_id: question.id,
          sort_order: nextOrder + index,
          marks: Number(question.marks || 1),
          negative_marks: Number(question.negative_marks || 0),
        }))

      if (rowsToAdd.length === 0) {
        setMessage('चुने हुए सभी Questions इस Test में पहले से जुड़े हुए हैं।')
      } else {
        const { error: insertError } = await supabase.from('test_questions').insert(rowsToAdd)
        if (insertError) throw insertError
        setMessage(`${rowsToAdd.length} Questions इस Test में जोड़ दिए गए।`)
      }
      setSelectedIds([])
      onComplete()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Questions को Test में जोड़ना संभव नहीं हुआ।')
    } finally {
      setImporting(false)
    }
  }

  const filteredQuestions = useMemo(() => {
    return questions.filter(question => {
      const text = [
        question.question_text_hi,
        question.question_text_en,
        question.question_text,
        question.source_name,
        question.source_title,
      ]
        .filter(Boolean)
        .join(' ')
        .toLowerCase()

      const searchMatch = text.includes(search.toLowerCase())

      const reviewMatch =
        reviewFilter === 'all' ||
        question.review_status === reviewFilter

      const originMatch =
        originFilter === 'all' ||
        (originFilter === 'pyq' && question.question_origin === 'pyq') ||
        (originFilter === 'practice' && question.question_origin === 'practice') ||
        (originFilter === 'unclassified' && !question.question_origin)
      const activeMatch = reviewMode || activeFilter === 'all' ||
        (activeFilter === 'active' && question.is_active) ||
        (activeFilter === 'inactive' && !question.is_active)

      const subjectMatch =
        !reviewMode ||
        !reviewSubjectId ||
        (reviewSubjectId === '__unmapped__'
          ? !question.subject_id || !question.topic_id
          : question.subject_id === reviewSubjectId)

      const topicMatch =
        !reviewMode ||
        reviewSubjectId === '__unmapped__' ||
        !reviewTopicId ||
        question.topic_id === reviewTopicId

      return searchMatch && reviewMatch && originMatch && activeMatch && subjectMatch && topicMatch
    })
  }, [questions, search, reviewFilter, originFilter, activeFilter, reviewMode, reviewSubjectId, reviewTopicId])

  const unmappedSubjectTopicCount = useMemo(
    () => questions.filter(question => !question.subject_id || !question.topic_id).length,
    [questions],
  )

  const hasActiveBankFilters =
    search.trim().length > 0 ||
    reviewFilter !== 'all' ||
    originFilter !== 'all' ||
    (!reviewMode && activeFilter !== 'all') ||
    Boolean(reviewMode && (reviewSubjectId || reviewTopicId))

  // Search या Filter बदलते ही पहली Page पर लौटें।
  useEffect(() => {
    let active = true
    Promise.resolve().then(() => {
      if (active) setCurrentPage(1)
    })
    return () => { active = false }
  }, [search, reviewFilter, originFilter, activeFilter, reviewSubjectId, reviewTopicId, testId, selectedBankTestId])

  const effectivePageSize = questionsPerPage === 0
    ? Math.max(filteredQuestions.length, 1)
    : questionsPerPage
  const totalPages = Math.max(1, Math.ceil(filteredQuestions.length / effectivePageSize))
  const safeCurrentPage = Math.min(currentPage, totalPages)
  const pageQuestions = filteredQuestions.slice(
    (safeCurrentPage - 1) * effectivePageSize,
    safeCurrentPage * effectivePageSize,
  )

  const reviewSubjectNameMap = useMemo(
    () => new Map(reviewSubjects.map(subject => [subject.id, subject.name])),
    [reviewSubjects],
  )

  const reviewTopicNameMap = useMemo(
    () => new Map(reviewTopics.map(topic => [topic.id, topic.name])),
    [reviewTopics],
  )

  // ---------------------------------------------------
  // Selection Management
  // ---------------------------------------------------

  function select10PendingQuestions() {
    const ids = filteredQuestions
      .filter(question => question.review_status === 'pending')
      .slice(0, 10)
      .map(question => question.id)
    setSelectedIds(ids)
    setError('')
    setMessage(ids.length
      ? `${ids.length} Pending Questions Select हुए। अब Auto Verify & Approve दबाएँ।`
      : 'इस Filter में कोई Pending Question उपलब्ध नहीं है।')
  }

  function toggleSelection(id: string) {
    setSelectedIds(previous =>
      previous.includes(id)
        ? previous.filter(item => item !== id)
        : [...previous, id],
    )
  }

  function selectVerifiedReadyQuestions() {
    const readyIds = filteredQuestions
      .filter(question =>
        question.review_status === 'pending' &&
        question.source_verified &&
        question.answer_verified &&
        question.fact_verified,
      )
      .map(question => question.id)
    setSelectedIds(readyIds)
    if (readyIds.length === 0) {
      setError('इस Filter में कोई ऐसा Pending Question नहीं है जिसकी तीनों Verification Save हों।')
    } else {
      setError('')
      setMessage(`${readyIds.length} पूरी तरह Verified Pending Questions Select हुए।`)
    }
  }

  function toggleSelectAll() {
    // Select All केवल वर्तमान दिखाई दे रहे 20 Questions पर लागू होगा।
    const allSelected =
      pageQuestions.length > 0 &&
      pageQuestions.every(question => selectedIds.includes(question.id))

    if (allSelected) {
      setSelectedIds(previous =>
        previous.filter(id => !pageQuestions.some(question => question.id === id)),
      )
    } else {
      setSelectedIds(previous => [
        ...new Set([...previous, ...pageQuestions.map(question => question.id)]),
      ])
    }
  }

  // ---------------------------------------------------
  // Dashboard Statistics
  // ---------------------------------------------------


  const pendingCount = questions.filter(
    item => item.review_status === 'pending',
  ).length

  const approvedCount = questions.filter(
    item => item.review_status === 'approved',
  ).length

  const rejectedCount = questions.filter(
    item => item.review_status === 'rejected',
  ).length

  const verifiedReadyCount = questions.filter(item =>
    item.review_status === 'pending' && item.source_verified && item.answer_verified && item.fact_verified,
  ).length

  const filteredVerifiedReadyCount = filteredQuestions.filter(item =>
    item.review_status === 'pending' && item.source_verified && item.answer_verified && item.fact_verified,
  ).length

  const allFilteredSelected =
    pageQuestions.length > 0 &&
    pageQuestions.every(item => selectedIds.includes(item.id))

  // ===================================================
  // केवल CSV Import Panel: सामान्य Questions स्क्रीन में
  // पूरा Advanced Question Bank दोबारा दिखाने से बचाएँ।
  // ===================================================

  if (importOnly) {
    return (
      <div className="q-advanced-panel">
        <div className={`q-import-card ${testId ? 'q-workspace-import-card' : ''}`}>
          <div>
            <h4><FileSpreadsheet size={19} /> Bulk Question Import (Hindi + English)</h4>
            <p>
              पहले CSV Template डाउनलोड करें। सभी Questions, चारों Options और Explanation
              Hindi तथा English दोनों भाषाओं में भरें। हर Row में question_origin को pyq या practice लिखें।
            </p>
            <p className="q-quality-disclaimer">
              PYQ के लिए original_exam_name और original_exam_year वैकल्पिक हैं; उपलब्ध हों तो भरें। Practice के लिए ये Columns खाली रखें। Import से पहले supabase/migrations/003_pyq_test_classification.sql Migration Supabase SQL Editor में लागू करें, क्योंकि यही Question Classification Columns बनाती है।
            </p>
            <button
              type="button"
              className="q-advanced-btn"
              onClick={downloadTemplate}
              disabled={importing}
            >
              <Download size={16} /> CSV Template
            </button>
          </div>

          <input
            ref={fileInputRef}
            type="file"
            accept=".csv,text/csv"
            hidden
            onChange={event => {
              void handleCSVFile(event.target.files?.[0])
              // एक ही CSV दोबारा चुनने पर भी onChange चले
              event.currentTarget.value = ''
            }}
          />

          <button
            type="button"
            className="q-advanced-btn q-import-btn"
            disabled={!(testId || selectedBankTestId) || importing || loading}
            onClick={() => fileInputRef.current?.click()}
          >
            <Upload size={17} />
            {importing ? 'Importing...' : 'Upload CSV'}
          </button>
        </div>

        {message && (
          <div className="q-advanced-success">
            <CheckCircle size={17} /> {message}
          </div>
        )}

        {error && (
          <div className="q-advanced-error">
            <AlertCircle size={17} /> {error}
            <button type="button" onClick={() => setError('')}>
              <X size={15} />
            </button>
          </div>
        )}

        {importErrors.length > 0 && (
          <div className="q-import-errors">
            <h4><ShieldAlert size={18} /> Import Validation Report</h4>
            {importErrors.map((item, index) => (
              <p key={`${item.row}-${index}`}>
                Row {item.row}: {item.message}
              </p>
            ))}
          </div>
        )}
      </div>
    )
  }

  // ===================================================
  // UI
  // ===================================================

  // Global Question Bank में पहले Category और फिर उसका Test/Paper चुनें।
  if (!reviewMode && !testId && !importOnly && !bankCategory) {
    return <QuestionBankCategories
      onSelect={setBankCategory}
      onCreated={(category, createdTest) => {
        setBankCategory(category)
        setBankTests([createdTest])
        setBankTestSubjectId(createdTest.subject_id || '')
        setBankTestTopicId(createdTest.topic_id || '')
        setSelectedBankTestId(createdTest.id)
        setSelectedIds([])
        setMessage('नया Test बन गया। अब इसमें Questions जोड़ें या CSV Upload करें।')
      }}
    />
  }

  if (!reviewMode && !testId && !importOnly && bankCategory && !selectedBankTestId) {
    return <QuestionBankTestList category={bankCategory} tests={bankTests} loading={bankTestsLoading}
      onBack={() => setBankCategory(null)} onSelect={id => { const selected = bankTests.find(item => item.id === id); setBankTestSubjectId(selected?.subject_id || ''); setBankTestTopicId(selected?.topic_id || ''); setSelectedBankTestId(id) }}
      onCreated={createdTest => {
        setBankTests(previous => [createdTest, ...previous.filter(item => item.id !== createdTest.id)])
        setBankTestSubjectId(createdTest.subject_id || '')
        setBankTestTopicId(createdTest.topic_id || '')
        setSelectedBankTestId(createdTest.id)
        setSelectedIds([])
        setMessage('नया Test बन गया। अब इसमें Questions जोड़ें या CSV Upload करें।')
      }} />
  }

  return (
    <div className={`q-advanced-panel ${reviewMode ? 'q-review-queue-mode' : ''} ${testId ? 'q-workspace-mode' : ''}`}>
      {/* Heading */}
      <div className={`q-advanced-heading ${reviewMode ? 'q-review-queue-heading' : ''}`}>
        <div>
          {reviewMode && <span className="q-review-queue-kicker">TESTKOSH · QUALITY CONTROL</span>}
          <h3>
            {reviewMode ? 'Question Review Queue' : testId ? 'Question Management' : selectedBankTestId ? (bankTests.find(item => item.id === selectedBankTestId)?.title_hi || bankTests.find(item => item.id === selectedBankTestId)?.title || 'Question Bank') : 'Question Bank'}
          </h3>
          {!reviewMode && selectedBankTestId && (
            <button type="button" className="q-advanced-btn" onClick={() => { setSelectedBankTestId(null); setBankTestSubjectId(''); setBankTestTopicId(''); setSelectedIds([]); setSearch('') }}>← Back to {bankCategory === 'pyq' ? 'PYQ Papers' : bankCategory === 'mcq' ? 'MCQ Practice' : bankCategory === 'subject_topic' ? 'Subject Based Topic Tests' : bankCategory === 'current_affairs' ? 'Current Affairs' : 'Daily Quiz'}</button>
          )}
          <p>
            {reviewMode
              ? 'हर Question को विश्वसनीय स्रोत से जाँचें, सही उत्तर Verify करें और फिर Approval दें।'
              : testId ? 'इस Test में Questions जोड़ें, जाँचें और व्यवस्थित करें।' : 'CSV Import, Duplicate Detection और Admin Review'}
          </p>
          {reviewMode && (
            <div className="q-review-queue-meta">
              <span><i /> Admin Verification Workspace</span>
              <span>Source · Answer · Fact Check</span>
            </div>
          )}
        </div>

        {!reviewMode && !importOnly && (
          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            <button
              type="button"
              className="q-advanced-btn q-import-btn"
              onClick={() => setShowManualForm(true)}
              disabled={loading || importing || reviewing}
            >
              <Plus size={16} /> Add Question
            </button>
            <button
              type="button"
              className="q-advanced-btn"
              onClick={downloadTemplate}
              disabled={importing}
            >
              <Download size={16} /> CSV Template
            </button>
          </div>
        )}
      </div>

      {/* Main Statistics */}
      <div className={`q-advanced-stats ${reviewMode ? 'q-review-queue-stats' : ''}`}>
        <div>
          <span>{reviewMode ? 'Total in Queue' : 'Total Questions'}</span>
          <strong>{questions.length}</strong>
          {reviewMode && <small>सभी Subjects और Topics के Questions</small>}
        </div>
        <div>
          <span>{reviewMode ? 'Pending Review' : 'Pending Questions'}</span>
          <strong>{pendingCount}</strong>
          {reviewMode && <small>Admin action बाकी</small>}
        </div>
        <div>
          <span>{reviewMode ? 'Approved' : 'Approved'}</span>
          <strong>{approvedCount}</strong>
          {reviewMode && <small>Verification पूरी</small>}
        </div>
        <div>
          <span>{reviewMode ? 'Rejected' : 'Selected'}</span>
          <strong>{reviewMode ? rejectedCount : selectedIds.length}</strong>
          {reviewMode && <small>सुधार आवश्यक</small>}
        </div>
      </div>

      {/* Quality Dashboard */}
      {reviewMode && <div className="q-quality-dashboard q-review-queue-quality">
        <div className="q-quality-card">
          <span><Clock size={16} /> Pending Review</span>
          <strong>{pendingCount}</strong>
        </div>

        <div className="q-quality-card">
          <span><CheckCircle size={16} /> Approved</span>
          <strong>{approvedCount}</strong>
        </div>

        <div className="q-quality-card">
          <span><Ban size={16} /> Rejected</span>
          <strong>{rejectedCount}</strong>
        </div>
        <div className="q-quality-card">
          <span><Check size={16} /> Verified · Ready</span>
          <strong>{verifiedReadyCount}</strong>
        </div>
      </div>}

      {!reviewMode && (
        <>
          {/* CSV Import */}
          <div className={`q-import-card ${testId ? "q-workspace-import-card" : ""}`}>
            <div className="q-import-main">
              <div className="q-import-heading-row">
                <h4><FileSpreadsheet size={19} /> Bulk Question Import{categoryFolderName ? ` · ${categoryFolderName} Folder` : ''}</h4>
                <button
                  type="button"
                  className="q-advanced-btn q-import-btn"
                  disabled={!(testId || selectedBankTestId) || importing || loading || classificationMigrationReady !== true}
                  onClick={() => fileInputRef.current?.click()}
                >
                  <Upload size={17} />
                  {importing ? 'Importing...' : 'Upload CSV'}
                </button>
              </div>
              <p>
                {categoryFolderName ? `${categoryFolderName} Folder में CSV Upload करें। Questions अपने-आप इसी चुने हुए Test से जुड़ेंगे; दूसरी Categories के Questions यहाँ नहीं दिखेंगे।` : 'CSV Template Download करें और जरूरी Question Details भरकर Questions Upload करें।'}
              </p>
            </div>

            {classificationMigrationReady === false && <p className="q-quality-disclaimer">
              Question Classification Migration अभी लागू नहीं है। पहले Supabase SQL Editor में <strong>003_pyq_test_classification.sql</strong> चलाएँ। Migration सफल होने तक CSV Upload बंद रहेगा।
            </p>}

            <input
              ref={fileInputRef}
              type="file"
              accept=".csv,text/csv"
              hidden
              onChange={event => {
                void handleCSVFile(event.target.files?.[0])
              }}
            />
          </div>
        </>
      )}

      {/* Messages */}
      {message && (
        <div className="q-advanced-success">
          <CheckCircle size={17} /> {message}
        </div>
      )}

      {error && (
        <div className="q-advanced-error">
          <AlertCircle size={17} /> {error}

          <button type="button" onClick={() => setError('')}>
            <X size={15} />
          </button>
        </div>
      )}

      {/* Import Validation Report */}
      {importErrors.length > 0 && (
        <div className="q-import-errors">
          <h4><ShieldAlert size={18} /> Import Validation Report</h4>

          {importErrors.map((item, index) => (
            <p key={`${item.row}-${index}`}>
              Row {item.row}: {item.message}
            </p>
          ))}
        </div>
      )}

      {/* Search and Filters */}
      <div className="q-advanced-toolbar">
        <div className="q-advanced-search">
          <Search size={17} />
          <input
            value={search}
            onChange={event => setSearch(event.target.value)}
            placeholder={reviewMode ? "प्रश्न, Source या Title खोजें..." : "Hindi या English Question खोजें..."}
            aria-label="Search questions"
          />
          {search && (
            <button type="button" className="q-review-search-clear" onClick={() => setSearch('')} aria-label="Clear search" title="Clear search">
              <X size={15} />
            </button>
          )}
        </div>

        {reviewMode && (
          <>
            <select
              value={reviewSubjectId}
              onChange={event => {
                setReviewSubjectId(event.target.value)
                setReviewTopicId('')
                setSelectedIds([])
              }}
              aria-label="Filter by Subject"
            >
              <option value="">All Subjects</option>
              <option value="__unmapped__">
                Unmapped / बिना Subject-Topic ({unmappedSubjectTopicCount})
              </option>
              {reviewSubjects.map(subject => (
                <option key={subject.id} value={subject.id}>{subject.name}</option>
              ))}
            </select>

            <select
              value={reviewTopicId}
              onChange={event => {
                setReviewTopicId(event.target.value)
                setSelectedIds([])
              }}
              disabled={!reviewSubjectId || reviewSubjectId === '__unmapped__'}
              aria-label="Filter by Topic"
            >
              <option value="">All Topics</option>
              {reviewTopics
                .filter(topic => !reviewSubjectId || topic.subject_id === reviewSubjectId)
                .map(topic => (
                  <option key={topic.id} value={topic.id}>{topic.name}</option>
                ))}
            </select>
          </>
        )}

        {reviewMode ? (
          <div className="q-review-filter-tabs" role="group" aria-label="Review status filter">
            {([
              ['all', 'All', questions.length],
              ['pending', 'Pending', pendingCount],
              ['approved', 'Approved', approvedCount],
              ['rejected', 'Rejected', rejectedCount],
            ] as const).map(([value, label, count]) => (
              <button key={value} type="button" className={reviewFilter === value ? 'active' : ''} onClick={() => setReviewFilter(value)} aria-pressed={reviewFilter === value}>
                {label}<span>{count}</span>
              </button>
            ))}
          </div>
        ) : (
          <select value={reviewFilter} onChange={event => setReviewFilter(event.target.value as 'all' | 'pending' | 'approved' | 'rejected')}>
            <option value="all">All Reviews</option>
            <option value="pending">Pending Review</option>
            <option value="approved">Approved</option>
            <option value="rejected">Rejected</option>
          </select>
        )}

        {!reviewMode && (
          <select value={activeFilter}
            onChange={event => { setActiveFilter(event.target.value as 'all' | 'active' | 'inactive'); setSelectedIds([]) }}
            aria-label="Question Active Status Filter">
            <option value="all">All Questions ({questions.length})</option>
            <option value="active">Active ({questions.filter(q => q.is_active).length})</option>
            <option value="inactive">Deactive ({questions.filter(q => !q.is_active).length})</option>
          </select>
        )}
        <select
          value={originFilter}
          onChange={event =>
            setOriginFilter(event.target.value as 'all' | 'pyq' | 'practice' | 'unclassified')
          }
          aria-label="Question Origin Filter"
        >
          <option value="all">All Origins</option>
          <option value="pyq">PYQ Questions</option>
          <option value="practice">Practice Questions</option>
          <option value="unclassified">Unclassified / Legacy</option>
        </select>

        {hasActiveBankFilters && (
          <button
            type="button"
            className="q-advanced-btn"
            onClick={() => {
              setSearch('')
              setReviewFilter('all')
              setOriginFilter('all')
              setActiveFilter('all')
              setReviewSubjectId('')
              setReviewTopicId('')
              setSelectedIds([])
            }}
          >
            Reset Filters
          </button>
        )}

        <button
          type="button"
          className="q-advanced-btn"
          onClick={() => void loadQuestions()}
          disabled={loading || importing || reviewing}
        >
          <RefreshCw size={16} /> Refresh
        </button>
      </div>

      {/* Bulk Actions */}
      <div className={`q-bulk-toolbar ${reviewMode ? 'q-review-queue-bulk-toolbar' : ''}`}>
        <span>{selectedIds.length} Selected · Verify Limit: 10</span>
        {reviewMode ? (
          <>
            <small>एक बार में 10 Questions चुनें और automatic validation व approval करें।</small>
            <button type="button" onClick={select10PendingQuestions} disabled={loading || importing || reviewing || filteredQuestions.every(question => question.review_status !== 'pending')}>Select 10 Pending</button>
            <button type="button" onClick={selectVerifiedReadyQuestions} disabled={loading || importing || reviewing || filteredVerifiedReadyCount === 0}>
              Select Verified Ready ({filteredVerifiedReadyCount})
            </button>
            <button type="button" onClick={() => void autoVerifySelectedQuestions()} disabled={loading || importing || reviewing || selectedIds.length === 0 || selectedIds.length > 10}>
              <Check size={15} /> Auto Verify & Approve ({selectedIds.length}/10)
            </button>
            <button type="button" onClick={() => void updateQuestionReview(selectedIds, 'rejected')} disabled={loading || importing || reviewing || selectedIds.length === 0}>
              <Ban size={15} /> Reject Selected
            </button>
            <button type="button" onClick={() => setSelectedIds([])} disabled={selectedIds.length === 0}>Clear Selection</button>
          </>
        ) : (
          <>
            <button type="button" onClick={select10PendingQuestions} disabled={loading || importing || reviewing || filteredQuestions.every(question => question.review_status !== 'pending')}>Select 10 Pending</button>
            {testId && (
              <button
                type="button"
                onClick={() => void addSelectedQuestionsToTest()}
                disabled={loading || importing || selectedIds.length === 0}
              >
                Add Selected to This Test
              </button>
            )}
            <button type="button" onClick={() => void autoVerifySelectedQuestions()} disabled={loading || importing || reviewing || selectedIds.length === 0 || selectedIds.length > 10} title="एक बार में अधिकतम 10 Questions की automatic validation"><Check size={15} /> Auto Verify & Approve ({selectedIds.length}/10)</button>
            <button type="button" onClick={() => void updateQuestionReview(selectedIds, 'rejected')} disabled={loading || importing || reviewing || selectedIds.length === 0}><Ban size={15} /> Reject Selected</button>
            <button type="button" onClick={() => void bulkUpdateMarks()} disabled={loading || importing || reviewing || selectedIds.length === 0}>Update Marks</button>
            <button type="button" onClick={() => setSelectedIds([])} disabled={selectedIds.length === 0}>Clear Selection</button>
          </>
        )}
      </div>

      <div className="q-question-pagination">
        <span>
          {filteredQuestions.length === 0
            ? '0 Questions'
            : `${(safeCurrentPage - 1) * effectivePageSize + 1}–${Math.min(safeCurrentPage * effectivePageSize, filteredQuestions.length)} of ${filteredQuestions.length} Questions`}
        </span>
        <div className="q-question-pagination-actions">
          <label style={{ display: 'inline-flex', alignItems: 'center', gap: 6, fontSize: 13, fontWeight: 600 }}>
            Show
            <select
              value={questionsPerPage}
              onChange={event => {
                setQuestionsPerPage(Number(event.target.value))
                setCurrentPage(1)
              }}
              aria-label="Questions per page"
              style={{ padding: '7px 9px', borderRadius: 8, border: '1px solid var(--admin-input-border, #cbd5e1)', background: 'var(--admin-input-bg, var(--admin-surface, #fff))', color: 'var(--admin-text, #111)' }}
            >
              <option value={20}>20 Questions</option>
              <option value={50}>50 Questions</option>
              <option value={100}>100 Questions</option>
              <option value={0}>All Questions</option>
            </select>
          </label>
          <button type="button" className="q-advanced-btn" onClick={() => setCurrentPage(1)} disabled={safeCurrentPage === 1}>First</button>
          <button type="button" className="q-advanced-btn" onClick={() => setCurrentPage(Math.max(1, safeCurrentPage - 1))} disabled={safeCurrentPage === 1}>Previous</button>
          <strong>Page {safeCurrentPage} / {totalPages}</strong>
          <button type="button" className="q-advanced-btn" onClick={() => setCurrentPage(Math.min(totalPages, safeCurrentPage + 1))} disabled={safeCurrentPage >= totalPages}>Next</button>
          <button type="button" className="q-advanced-btn" onClick={() => setCurrentPage(totalPages)} disabled={safeCurrentPage >= totalPages}>Last</button>
        </div>
      </div>

      <QuestionBankTable
        questions={pageQuestions}
        questionNumberOffset={(safeCurrentPage - 1) * effectivePageSize}
        loading={loading}
        reviewMode={reviewMode}
        reviewFilter={reviewFilter}
        search={search}
        allFilteredSelected={allFilteredSelected}
        selectedIds={selectedIds}
        importing={importing}
        reviewing={reviewing}
        reviewSubjectNameMap={reviewSubjectNameMap}
        reviewTopicNameMap={reviewTopicNameMap}
        onToggleSelectAll={toggleSelectAll}
        onToggleSelection={toggleSelection}
        onClearSearch={() => setSearch('')}
        onEdit={setEditQuestionId}
        onPreview={setPreviewQuestion}
        onToggleActive={question => void updateQuestionActiveStatus([question.id], !question.is_active)}
        onDelete={setPendingDeleteQuestion}
      />

      {selectedIds.length > 0 && !reviewMode && (
        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', margin: '10px 0' }}>
          <button type="button" className="q-advanced-btn" disabled={loading || importing || reviewing}
            onClick={() => void updateQuestionActiveStatus(selectedIds, false)}>Deactivate Selected ({selectedIds.length})</button>
          <button type="button" className="q-advanced-btn" disabled={loading || importing || reviewing}
            onClick={() => void updateQuestionActiveStatus(selectedIds, true)}>Activate Selected ({selectedIds.length})</button>
        </div>
      )}

      {pendingDeleteQuestion && (
        <div role="presentation"
          onMouseDown={event => { if (event.target === event.currentTarget && !loading) setPendingDeleteQuestion(null) }}
          style={{ position: 'fixed', inset: 0, zIndex: 1800, background: 'rgba(10,18,32,0.62)', display: 'grid', placeItems: 'center', padding: 16 }}>
          <div role="dialog" aria-modal="true" aria-labelledby="qb-delete-title"
            style={{ width: 'min(460px, 100%)', background: 'var(--admin-surface, #fff)', color: 'var(--admin-text, #111)', border: '1px solid var(--admin-border, #e2e8f0)', borderRadius: 14, padding: 20, display: 'grid', gap: 14 }}>
            <h3 id="qb-delete-title" style={{ margin: 0 }}>Delete Question?</h3>
            <p style={{ margin: 0, lineHeight: 1.6 }}>यदि Question किसी Test से जुड़ा है तो पुराने Test/Results सुरक्षित रखने के लिए इसे Deactive किया जाएगा। अन्यथा यह स्थायी रूप से Delete होगा।</p>
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8 }}>
              <button type="button" className="q-advanced-btn" onClick={() => setPendingDeleteQuestion(null)} disabled={loading}>Cancel</button>
              <button type="button" className="q-advanced-btn" onClick={() => void confirmDeleteQuestion()} disabled={loading}
                style={{ background: '#dc2626', color: '#fff', borderColor: '#dc2626' }}>
                {loading ? 'Processing...' : 'Confirm Delete'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Manual Question Entry Form */}
      {showManualForm && !reviewMode && (
        <ManualQuestionForm
          testId={testId || selectedBankTestId || undefined}
          onClose={() => setShowManualForm(false)}
          onSaved={() => {
            // नया Question और Test Mapping दोनों Refresh करें।
            void loadQuestions()
            onComplete()
            setMessage('Question सफलतापूर्वक Save हुआ और Pending Review में भेजा गया।')
          }}
        />
      )}

      {/* Existing Question Edit Form */}
      {editQuestionId && (
        <EditQuestionForm
          questionId={editQuestionId}
          onClose={() => setEditQuestionId(null)}
          onSaved={() => {
            // Updated Question, Options, Answer और Review Status फिर से Load करें।
            void loadQuestions()
            onComplete()
            setMessage('Question और चुना गया Approval Status सफलतापूर्वक Update हुआ।')
          }}
          onNext={() => {
            const currentIndex = filteredQuestions.findIndex(item => item.id === editQuestionId)
            const nextQuestion = currentIndex >= 0
              ? filteredQuestions[currentIndex + 1]
              : undefined
            if (nextQuestion) {
              const pageSize = questionsPerPage === 0 ? filteredQuestions.length || 1 : questionsPerPage
              const nextPage = Math.floor(
                filteredQuestions.findIndex(item => item.id === nextQuestion.id) / pageSize,
              ) + 1
              setCurrentPage(nextPage)
              setEditQuestionId(nextQuestion.id)
              setMessage('अगला Question Edit के लिए खुल गया है।')
            } else {
              setEditQuestionId(null)
              setMessage('इस Filter में आगे कोई Question नहीं है।')
            }
          }}
        />
      )}

      {/* Full Question Preview */}
      {previewQuestion && (
        <QuestionPreview
          key={previewQuestion.id}
          question={previewQuestion}
          onClose={() => setPreviewQuestion(null)}
        />
      )}

      {/* CSV Import Confirmation Modal */}
      {pendingImport && (
        <div
          role="presentation"
          onMouseDown={event => { if (event.target === event.currentTarget && !importing) setPendingImport(null) }}
          style={{ position: 'fixed', inset: 0, zIndex: 1600, background: 'rgba(10,18,32,0.58)', display: 'grid', placeItems: 'center', padding: 16 }}
        >
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="qb-import-confirm-title"
            style={{ width: 'min(480px, 100%)', background: 'var(--admin-surface, #fff)', color: 'var(--admin-text, #111)', border: '1px solid var(--admin-border, #e2e8f0)', borderRadius: 14, padding: 20, display: 'grid', gap: 14 }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 10 }}>
              <h3 id="qb-import-confirm-title" style={{ margin: 0, fontSize: 17 }}>Confirm CSV Import</h3>
              <button type="button" className="q-advanced-btn" onClick={() => setPendingImport(null)} disabled={importing}><X size={15} /></button>
            </div>
            <div style={{ fontSize: 14, lineHeight: 1.55, color: 'var(--admin-text)' }}>
              <p style={{ margin: '0 0 8px' }}><strong>{pendingImport.rows.length}</strong> नए Questions Import होंगे।</p>
              <p style={{ margin: '0 0 8px' }}><strong>{pendingImport.errorCount}</strong> Rows में Error या Duplicate है (इन्हें Skip किया जाएगा)।</p>
              <p style={{ margin: 0, color: 'var(--admin-muted)', fontSize: 13 }}>नए Questions पहले Pending Review में रहेंगे। क्या आप Import जारी रखना चाहते हैं?</p>
            </div>
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8 }}>
              <button type="button" className="q-advanced-btn" onClick={() => setPendingImport(null)} disabled={importing}>Cancel</button>
              <button
                type="button"
                className="q-advanced-btn q-advanced-btn-primary"
                disabled={importing}
                onClick={() => {
                  const rows = pendingImport.rows
                  setPendingImport(null)
                  void importQuestions(rows)
                }}
              >
                <Upload size={15} /> Confirm Import ({pendingImport.rows.length})
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Question Rejection Reason Modal */}
      {pendingReject && (
        <div
          role="presentation"
          onMouseDown={event => { if (event.target === event.currentTarget && !reviewing) setPendingReject(null) }}
          style={{ position: 'fixed', inset: 0, zIndex: 1700, background: 'rgba(10,18,32,0.62)', display: 'grid', placeItems: 'center', padding: 16 }}
        >
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="qb-reject-modal-title"
            style={{ width: 'min(480px, 100%)', background: 'var(--admin-surface, #fff)', color: 'var(--admin-text, #111)', border: '1px solid var(--admin-border, #e2e8f0)', borderRadius: 14, padding: 20, display: 'grid', gap: 14 }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 10 }}>
              <h3 id="qb-reject-modal-title" style={{ margin: 0, fontSize: 17 }}>
                Reject {pendingReject.questionIds.length} Question{pendingReject.questionIds.length > 1 ? 's' : ''}
              </h3>
              <button type="button" className="q-advanced-btn" onClick={() => setPendingReject(null)} disabled={reviewing}><X size={15} /></button>
            </div>
            <label style={{ display: 'grid', gap: 6, fontSize: 13, fontWeight: 600 }}>
              Rejection का कारण लिखें (अनिवार्य):
              <textarea
                value={rejectNote}
                onChange={event => { setRejectNote(event.target.value); setRejectModalError('') }}
                rows={3}
                placeholder="जैसे: उत्तर विकल्प गलत है / स्रोत प्रमाणित नहीं है..."
                style={{ width: '100%', boxSizing: 'border-box', padding: '10px 12px', borderRadius: 9, border: '1px solid var(--admin-input-border, #cbd5e1)', background: 'var(--admin-input-bg, var(--admin-surface, #fff))', color: 'var(--admin-text, #111)', fontSize: 14, resize: 'vertical' }}
              />
            </label>
            {rejectModalError && (
              <div style={{ color: '#b91c1c', fontSize: 13, fontWeight: 600 }}>{rejectModalError}</div>
            )}
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8 }}>
              <button type="button" className="q-advanced-btn" onClick={() => setPendingReject(null)} disabled={reviewing}>Cancel</button>
              <button
                type="button"
                className="q-advanced-btn"
                disabled={reviewing}
                style={{ background: '#dc2626', color: '#fff', borderColor: '#dc2626' }}
                onClick={async () => {
                  const trimmed = rejectNote.trim()
                  if (!trimmed) {
                    setRejectModalError('Rejected Question के लिए Rejection Note अनिवार्य है।')
                    return
                  }
                  const target = pendingReject
                  const ok = await updateQuestionReview(target.questionIds, 'rejected', undefined, trimmed)
                  if (ok) {
                    setPendingReject(null)
                    if (target.closePreviewOnSuccess) {
                      setPreviewQuestion(null)
                    }
                  }
                }}
              >
                <Ban size={15} /> {reviewing ? 'Rejecting...' : 'Confirm Reject'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Bulk Marks Update Modal */}
      {showBulkMarksModal && (
        <div
          role="presentation"
          onMouseDown={event => { if (event.target === event.currentTarget && !loading) setShowBulkMarksModal(false) }}
          style={{ position: 'fixed', inset: 0, zIndex: 1600, background: 'rgba(10,18,32,0.58)', display: 'grid', placeItems: 'center', padding: 16 }}
        >
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="qb-bulk-marks-title"
            style={{ width: 'min(460px, 100%)', background: 'var(--admin-surface, #fff)', color: 'var(--admin-text, #111)', border: '1px solid var(--admin-border, #e2e8f0)', borderRadius: 14, padding: 20, display: 'grid', gap: 14 }}
          >
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: 10 }}>
              <h3 id="qb-bulk-marks-title" style={{ margin: 0, fontSize: 17 }}>
                Bulk Update Marks ({selectedIds.length} Selected)
              </h3>
              <button type="button" className="q-advanced-btn" onClick={() => setShowBulkMarksModal(false)} disabled={loading}><X size={15} /></button>
            </div>
            <p style={{ margin: 0, fontSize: 13, color: 'var(--admin-muted)', lineHeight: 1.5 }}>
              चुने गए {selectedIds.length} Questions और उनसे जुड़े सभी Test Mappings के Marks बदल जाएँगे और उनकी Approval हटकर दोबारा Pending Review हो जाएगी।
            </p>
            <div style={{ border: '1px solid var(--admin-border)', borderRadius: 9, padding: 10, fontSize: 12, lineHeight: 1.6, color: 'var(--admin-muted)' }}>
              <strong style={{ color: 'var(--admin-text)' }}>Selected Questions का वर्तमान Marks विवरण</strong>
              <div style={{ marginTop: 6, display: 'grid', gap: 4 }}>
                {questions
                  .filter(question => selectedIds.includes(question.id))
                  .slice(0, 12)
                  .map(question => (
                    <div key={question.id}>
                      Q{questions.findIndex(item => item.id === question.id) + 1}: {question.marks} Mark · {question.negative_marks} Negative
                    </div>
                  ))}
                {selectedIds.length > 12 && <small>और {selectedIds.length - 12} Questions…</small>}
              </div>
              <small style={{ display: 'block', marginTop: 6 }}>नीचे Default में पहले चुने गए Question के वर्तमान Marks दिखेंगे। Update करने पर यही Marks सभी चुने गए Questions पर लागू होंगे।</small>
            </div>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 12 }}>
              <label style={{ display: 'grid', gap: 6, fontSize: 13, fontWeight: 600 }}>
                Marks *
                <input
                  type="number"
                  step="any"
                  min="0.01"
                  value={bulkMarksInput}
                  onChange={event => { setBulkMarksInput(event.target.value); setBulkMarksError('') }}
                  style={{ width: '100%', boxSizing: 'border-box', padding: '10px 12px', borderRadius: 9, border: '1px solid var(--admin-input-border, #cbd5e1)', background: 'var(--admin-input-bg, var(--admin-surface, #fff))', color: 'var(--admin-text, #111)', fontSize: 14 }}
                />
              </label>
              <label style={{ display: 'grid', gap: 6, fontSize: 13, fontWeight: 600 }}>
                Negative Marks
                <input
                  type="number"
                  step="any"
                  min="0"
                  value={bulkNegativeInput}
                  onChange={event => { setBulkNegativeInput(event.target.value); setBulkMarksError('') }}
                  style={{ width: '100%', boxSizing: 'border-box', padding: '10px 12px', borderRadius: 9, border: '1px solid var(--admin-input-border, #cbd5e1)', background: 'var(--admin-input-bg, var(--admin-surface, #fff))', color: 'var(--admin-text, #111)', fontSize: 14 }}
                />
              </label>
            </div>
            {bulkMarksError && (
              <div style={{ color: '#b91c1c', fontSize: 13, fontWeight: 600 }}>{bulkMarksError}</div>
            )}
            <div style={{ display: 'flex', justifyContent: 'flex-end', gap: 8 }}>
              <button type="button" className="q-advanced-btn" onClick={() => setShowBulkMarksModal(false)} disabled={loading}>Cancel</button>
              <button
                type="button"
                className="q-advanced-btn q-advanced-btn-primary"
                disabled={loading}
                onClick={() => void confirmBulkUpdateMarks()}
              >
                <Check size={15} /> Update Marks
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}

// =====================================================