import { useEffect, useMemo, useState } from 'react'
import {
  Search,
  RefreshCw,
  Eye,
  X,
  Users,
  GraduationCap,
  ClipboardList,
  Mail,
  Phone,
  CalendarDays,
  Activity,
  FileSpreadsheet,
  ShieldBan,
  ShieldCheck,
  KeyRound,
} from 'lucide-react'
import { supabase } from '../lib/supabase'

// Admin RPC से मिलने वाले Student Data का Type
type Student = {
  student_id: string
  student_code?: string | null
  email: string
  full_name: string
  mobile_number: string
  registered_at: string
  total_attempts: number
  // Database में मौजूद Student Account Status (default active)
  account_status: 'active' | 'blocked'
}

// चुने हुए Student के Test Attempts का Type
type TestAttempt = {
  id: string
  test_id: string
  started_at: string
  submitted_at: string | null
  status: string
  total_questions: number
  attempted_questions: number
  correct_answers: number
  wrong_answers: number
  unanswered_questions: number
  obtained_marks: number
  total_marks: number
  time_taken_seconds: number
  tests: { title: string; title_hi: string | null; title_en: string | null } | null
}

type StudentFilter = 'all' | 'attempted' | 'not-started'
type AccountStatusFilter = 'all' | 'active' | 'blocked'

type AccountHistoryRow = {
  id: string
  action: string
  reason: string | null
  created_at: string
}
type StudentSort = 'newest' | 'most_attempts' | 'name'

const ATTEMPTS_PAGE_SIZE = 10

export default function StudentsPage() {
  const [students, setStudents] = useState<Student[]>([])
  const [search, setSearch] = useState('')
  const [filter, setFilter] = useState<StudentFilter>('attempted')
  const [accountFilter, setAccountFilter] = useState<AccountStatusFilter>('all')
  const [sortBy, setSortBy] = useState<StudentSort>('newest')
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [selectedStudent, setSelectedStudent] = useState<Student | null>(null)
  const [attempts, setAttempts] = useState<TestAttempt[]>([])
  const [attemptLoading, setAttemptLoading] = useState(false)
  const [attemptError, setAttemptError] = useState('')
  const [statusUpdatingId, setStatusUpdatingId] = useState<string | null>(null)
  const [confirmingBlockId, setConfirmingBlockId] = useState<string | null>(null)
  const [statusNotice, setStatusNotice] = useState('')
  const [actionError, setActionError] = useState('')
  const [accountHistory, setAccountHistory] = useState<AccountHistoryRow[]>([])
  const [resettingPasswordId, setResettingPasswordId] = useState<string | null>(null)
  const [attemptsPage, setAttemptsPage] = useState(1)

  // Supabase के मौजूदा Admin RPC से Registered Students प्राप्त करें
  async function loadStudents() {
    setLoading(true)
    setError('')

    try {
      // 1000-row PostgREST सीमा पार करने के लिए सभी पेज क्रम से पढ़ें
      async function fetchAllRows<T>(
        table: string,
        columns: string,
        orderColumn: string,
      ): Promise<{ data: T[]; error: Error | null }> {
        const PAGE_SIZE = 1000
        const rows: T[] = []
        for (let from = 0; ; from += PAGE_SIZE) {
          const { data, error: pageError } = await supabase
            .from(table)
            .select(columns)
            .order(orderColumn, { ascending: true })
            .range(from, from + PAGE_SIZE - 1)
          if (pageError) return { data: rows, error: pageError }
          if (data && data.length > 0) rows.push(...(data as T[]))
          if (!data || data.length < PAGE_SIZE) break
        }
        return { data: rows, error: null }
      }

      // Student Directory, Account Status और Short Student Code सुरक्षित रूप से पढ़ें
      const [studentsResult, statusResult, codeResult] = await Promise.all([
        supabase.rpc('get_admin_students'),
        fetchAllRows<{ user_id: string; status: string }>('student_account_status', 'user_id, status', 'user_id'),
        fetchAllRows<{ id: string; student_code: string | null }>('profiles', 'id, student_code', 'id'),
      ])

      if (studentsResult.error) throw studentsResult.error
      if (statusResult.error) throw statusResult.error

      const statusMap = new Map(
        statusResult.data.map((row) => [row.user_id, row.status]),
      )
      const codeMap = new Map<string, string>(
        !codeResult.error
          ? codeResult.data
              .filter((row) => Boolean(row.student_code))
              .map((row) => [row.id, row.student_code as string])
          : [],
      )

      setStudents(
        ((studentsResult.data ?? []) as Omit<Student, 'account_status'>[]).map((student) => ({
          ...student,
          student_code: student.student_code || codeMap.get(student.student_id) || null,
          // Status Table में Row न होने पर Account Active माना जाएगा
          account_status: statusMap.get(student.student_id) === 'blocked' ? 'blocked' : 'active',
        })),
      )
    } catch (loadError) {
      console.error('Admin Students Load Error:', loadError)
      setError(loadError instanceof Error ? loadError.message : 'Students Load नहीं हो सके।')
      setStudents([])
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    let active = true
    Promise.resolve().then(() => {
      if (active) void loadStudents()
    })
    return () => { active = false }
  }, [])

  // चुने हुए Student के Test Attempts की मौजूदा Query सुरक्षित रखें
  async function loadAttempts(student: Student) {
    setSelectedStudent(student)
    setAttempts([])
    setAttemptsPage(1)
    setAttemptError('')
    setAttemptLoading(true)

    try {
      const { data, error: queryError } = await supabase
        .from('test_attempts')
        .select(`
          id,
          test_id,
          started_at,
          submitted_at,
          status,
          total_questions,
          attempted_questions,
          correct_answers,
          wrong_answers,
          unanswered_questions,
          obtained_marks,
          total_marks,
          time_taken_seconds,
          tests ( title, title_hi, title_en )
        `)
        .eq('user_id', student.student_id)
        .order('started_at', { ascending: false })

      if (queryError) throw queryError

      setAttempts((data ?? []) as unknown as TestAttempt[])

      // Block / Unblock audit history सुरक्षित रूप से load करें
      const { data: historyData, error: historyError } = await supabase
        .from('student_account_history')
        .select('id, action, reason, created_at')
        .eq('student_id', student.student_id)
        .order('created_at', { ascending: false })
        .limit(20)
      if (!historyError && historyData) {
        setAccountHistory(historyData as AccountHistoryRow[])
      } else {
        setAccountHistory([])
      }
    } catch (loadError) {
      console.error('Student Attempts Load Error:', loadError)
      setAttemptError(loadError instanceof Error ? loadError.message : 'Test Attempts Load नहीं हुए।')
    } finally {
      setAttemptLoading(false)
    }
  }

  // Search, Activity Filter, Account Status और Sort सभी को एक साथ लागू करें
  const filteredStudents = useMemo(() => {
    const searchText = search.trim().toLowerCase()

    const matching = students.filter((student) => {
      const matchesSearch =
        (student.full_name || '').toLowerCase().includes(searchText) ||
        (student.email || '').toLowerCase().includes(searchText) ||
        (student.mobile_number || '').includes(searchText) ||
        (student.student_code || '').toLowerCase().includes(searchText) ||
        (student.student_id || '').toLowerCase().includes(searchText)

      const attemptCount = Number(student.total_attempts ?? 0)
      const matchesFilter =
        filter === 'all' ||
        (filter === 'attempted' && attemptCount > 0) ||
        (filter === 'not-started' && attemptCount === 0)

      const matchesAccount =
        accountFilter === 'all' || student.account_status === accountFilter

      return matchesSearch && matchesFilter && matchesAccount
    })

    return [...matching].sort((a, b) => {
      if (sortBy === 'most_attempts') {
        return Number(b.total_attempts ?? 0) - Number(a.total_attempts ?? 0)
      }
      if (sortBy === 'name') {
        const nameA = (a.full_name || a.email || '').toLowerCase()
        const nameB = (b.full_name || b.email || '').toLowerCase()
        return nameA.localeCompare(nameB)
      }
      const timeA = new Date(a.registered_at || 0).getTime()
      const timeB = new Date(b.registered_at || 0).getTime()
      return timeB - timeA
    })
  }, [students, search, filter, accountFilter, sortBy])

  // Student की संख्या से Summary Cards बनाएं
  const summary = useMemo(() => {
    const active = students.filter((student) => Number(student.total_attempts ?? 0) > 0).length
    const blocked = students.filter((student) => student.account_status === 'blocked').length
    const attemptsCount = students.reduce(
      (total, student) => total + Number(student.total_attempts ?? 0),
      0,
    )

    return {
      total: students.length,
      active,
      notStarted: students.length - active,
      blocked,
      activeAccounts: students.length - blocked,
      attempts: attemptsCount,
    }
  }, [students])

  // Date को सुरक्षित और readable format में दिखाएँ
  function formatDate(date: string | null) {
    if (!date) return '—'

    const parsedDate = new Date(date)
    if (Number.isNaN(parsedDate.getTime())) return '—'

    return parsedDate.toLocaleDateString('en-IN', {
      day: '2-digit',
      month: 'short',
      year: 'numeric',
    })
  }

  // Seconds को Minutes और Seconds में बदलें
  function formatTime(seconds: number) {
    const safeSeconds = Number(seconds ?? 0)
    const minutes = Math.floor(safeSeconds / 60)
    const remainingSeconds = safeSeconds % 60
    return `${minutes}m ${remainingSeconds}s`
  }

  function closeStudentDetails() {
    setSelectedStudent(null)
    setConfirmingBlockId(null)
    setAttempts([])
    setAttemptsPage(1)
    setAccountHistory([])
    setAttemptError('')
  }

  async function sendPasswordReset(student: Student) {
    if (!student.email) {
      setStatusNotice('इस Student का Email उपलब्ध नहीं है।')
      return
    }
    setResettingPasswordId(student.student_id)
    try {
      const { error } = await supabase.auth.resetPasswordForEmail(student.email)
      if (error) throw error
      setStatusNotice(`Password reset link ${student.email} पर भेज दिया गया है।`)
    } catch (err) {
      console.error('Password Reset Error:', err)
      setStatusNotice(err instanceof Error ? err.message : 'Password reset link नहीं भेजा जा सका।')
    } finally {
      setResettingPasswordId(null)
    }
  }

  const studentStats = useMemo(() => {
    const submitted = attempts.filter((a) => a.status === 'submitted')
    let pctSum = 0
    let pctCount = 0
    let bestPct: number | null = null
    let totalCorrect = 0
    let totalWrong = 0

    for (const a of submitted) {
      const obtained = Number(a.obtained_marks ?? 0)
      const total = Number(a.total_marks ?? 0)
      if (total > 0) {
        const pct = (obtained / total) * 100
        pctSum += pct
        pctCount += 1
        if (bestPct === null || pct > bestPct) bestPct = pct
      }
      totalCorrect += Number(a.correct_answers ?? 0)
      totalWrong += Number(a.wrong_answers ?? 0)
    }

    const totalAnswered = totalCorrect + totalWrong
    return {
      submittedCount: submitted.length,
      avgScorePct: pctCount > 0 ? pctSum / pctCount : null,
      bestScorePct: bestPct,
      accuracyPct: totalAnswered > 0 ? (totalCorrect / totalAnswered) * 100 : null,
    }
  }, [attempts])

  const totalAttemptPages = Math.max(1, Math.ceil(attempts.length / ATTEMPTS_PAGE_SIZE))
  const currentAttemptPage = Math.min(attemptsPage, totalAttemptPages)
  const paginatedAttempts = useMemo(() => {
    const start = (currentAttemptPage - 1) * ATTEMPTS_PAGE_SIZE
    return attempts.slice(start, start + ATTEMPTS_PAGE_SIZE)
  }, [attempts, currentAttemptPage])

  function exportStudentReportCSV() {
    if (!selectedStudent || attempts.length === 0) return
    const escapeCSV = (value: string | number) => `"${String(value ?? '').replace(/"/g, '""')}"`
    const headers = [
      'Student Name',
      'Email',
      'Mobile',
      'Test Name',
      'Status',
      'Obtained Marks',
      'Total Marks',
      'Correct',
      'Wrong',
      'Unanswered',
      'Time Taken',
      'Submitted On',
    ]
    const rows = attempts.map((attempt) => [
      selectedStudent.full_name || 'Name Not Available',
      selectedStudent.email || '',
      selectedStudent.mobile_number || '',
      attempt.tests?.title_hi || attempt.tests?.title_en || attempt.tests?.title || 'Test',
      attempt.status || 'Unknown',
      Number(attempt.obtained_marks ?? 0),
      Number(attempt.total_marks ?? 0),
      attempt.correct_answers ?? 0,
      attempt.wrong_answers ?? 0,
      attempt.unanswered_questions ?? 0,
      formatTime(attempt.time_taken_seconds),
      formatDate(attempt.submitted_at),
    ])
    const csvContent = [
      headers.map(escapeCSV).join(','),
      ...rows.map((row) => row.map(escapeCSV).join(',')),
    ].join('\r\n')
    const url = URL.createObjectURL(new Blob(['\uFEFF' + csvContent], { type: 'text/csv;charset=utf-8;' }))
    const link = document.createElement('a')
    const safeName = (selectedStudent.full_name || 'student').replace(/[^a-z0-9]+/gi, '_').toLowerCase()
    link.href = url
    link.download = `TestKosh_${safeName}_Report_${new Date().toISOString().slice(0, 10)}.csv`
    document.body.appendChild(link)
    link.click()
    document.body.removeChild(link)
    URL.revokeObjectURL(url)
    setStatusNotice(`${selectedStudent.full_name || 'Student'} की report CSV में export हो गई।`)
  }

  function exportStudentsCSV() {
    if (filteredStudents.length === 0) {
      setStatusNotice('Export करने के लिए कोई Student रिकॉर्ड नहीं मिला।')
      return
    }

    const headers = [
      'Full Name',
      'Email',
      'Mobile Number',
      'Student ID',
      'Registered On',
      'Total Attempts',
      'Activity',
      'Account Status',
    ]

    const escapeCSV = (value: string | number) => {
      const text = String(value ?? '')
      return `"${text.replace(/"/g, '""')}"`
    }

    const rows = filteredStudents.map((student) => [
      student.full_name || 'Name Not Available',
      student.email || '',
      student.mobile_number || '',
      student.student_code || student.student_id,
      formatDate(student.registered_at),
      Number(student.total_attempts ?? 0),
      Number(student.total_attempts ?? 0) > 0 ? 'Active' : 'Not Started',
      student.account_status === 'blocked' ? 'Blocked' : 'Active',
    ])

    const csvContent = [
      headers.map(escapeCSV).join(','),
      ...rows.map((row) => row.map(escapeCSV).join(',')),
    ].join('\r\n')

    const blob = new Blob(['\uFEFF' + csvContent], {
      type: 'text/csv;charset=utf-8;',
    })
    const url = URL.createObjectURL(blob)
    const link = document.createElement('a')
    link.href = url
    link.download = `TestKosh_Students_${new Date().toISOString().slice(0, 10)}.csv`
    document.body.appendChild(link)
    link.click()
    document.body.removeChild(link)
    URL.revokeObjectURL(url)
    setStatusNotice(`${filteredStudents.length} students CSV में export हो गए।`)
  }

  // apps/admin_web/src/pages/StudentsPage.tsx

  async function toggleAccountStatus(student: Student) {
    const action = student.account_status === 'blocked' ? 'unblock' : 'block'
    const nextStatus: 'active' | 'blocked' = action === 'block' ? 'blocked' : 'active'

    setConfirmingBlockId(null)
    setStatusUpdatingId(student.student_id)
    setActionError('')
    setStatusNotice('')

    try {
      const { data, error: fnError } = await supabase.functions.invoke('manage-student', {
        body: {
          student_id: student.student_id,
          action,
          reason: action === 'block' ? 'Blocked by Admin from Student Directory' : '',
        },
      })

      if (fnError) {
        let detailedMessage = fnError.message || 'Account status अपडेट नहीं हो सका।'
        const ctx = (fnError as { context?: Response }).context
        if (ctx && typeof ctx.json === 'function') {
          try {
            const errBody = await ctx.json() as { error?: string }
            if (errBody?.error) detailedMessage = errBody.error
          } catch {
            // Keep fallback message
          }
        }
        throw new Error(detailedMessage)
      }
      if (data?.error) throw new Error(data.error)

      setStudents((prev) =>
        prev.map((item) =>
          item.student_id === student.student_id
            ? { ...item, account_status: nextStatus }
            : item,
        ),
      )
      setSelectedStudent((prev) =>
        prev && prev.student_id === student.student_id
          ? { ...prev, account_status: nextStatus }
          : prev,
      )
      setStatusNotice(
        nextStatus === 'blocked'
          ? `${student.full_name || student.email} का अकाउंट Auth और Database दोनों में Blocked कर दिया गया है।`
          : `${student.full_name || student.email} का अकाउंट पुनः Active कर दिया गया है।`,
      )
    } catch (updateError) {
      console.error('Update Student Status Error:', updateError)
      const message =
        updateError instanceof Error
          ? updateError.message
          : 'Account status अपडेट नहीं हो सका।'
      setActionError(message)

      const lowerMsg = message.toLowerCase()
      if (lowerMsg.includes('already blocked') || lowerMsg.includes('not blocked')) {
        await loadStudents()
        setSelectedStudent((prev) =>
          prev && prev.student_id === student.student_id
            ? {
                ...prev,
                account_status: lowerMsg.includes('already blocked') ? 'blocked' : 'active',
              }
            : prev,
        )
      }
    } finally {
      setStatusUpdatingId(null)
    }
  }
  return (
    <div className="students-page">
      {/* Navy Hero Header */}
      <section className="students-hero">
        <div className="students-hero-content">
          <span className="students-eyebrow">STUDENT DIRECTORY</span>
          <h1>Students Management</h1>
          <p>Registered learners, उनकी activity और test performance एक जगह देखें।</p>
          <div className="students-hero-meta">
            <span><Users size={15} /> {summary.total.toLocaleString('en-IN')} Registered</span>
            <span><Activity size={15} /> {summary.active.toLocaleString('en-IN')} Active Learners</span>
          </div>
        </div>
        <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap', zIndex: 1 }}>
          <button
            className="students-refresh-button"
            type="button"
            onClick={exportStudentsCSV}
            disabled={loading || filteredStudents.length === 0}
          >
            <FileSpreadsheet size={17} />
            Export CSV ({filteredStudents.length})
          </button>
          <button
            className="students-refresh-button"
            type="button"
            onClick={loadStudents}
            disabled={loading}
          >
            <RefreshCw size={17} className={loading ? 'students-spin' : ''} />
            {loading ? 'Refreshing...' : 'Refresh Students'}
          </button>
        </div>
        <div className="students-hero-decoration" aria-hidden="true">
          <GraduationCap size={104} />
        </div>
      </section>

      {statusNotice && (
        <div
          role="status"
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            gap: 12,
            padding: '11px 15px',
            borderRadius: 12,
            background: 'var(--tk-success-bg)',
            color: 'var(--tk-success-text)',
            fontSize: 13,
            fontWeight: 600,
          }}
        >
          <span>{statusNotice}</span>
          <button
            type="button"
            onClick={() => setStatusNotice('')}
            aria-label="Dismiss notice"
            style={{
              background: 'transparent',
              border: 0,
              color: 'inherit',
              cursor: 'pointer',
              display: 'inline-flex',
            }}
          >
            <X size={16} />
          </button>
        </div>
      )}

      {/* Live Summary Cards */}
      <section className="students-summary-grid" aria-label="Student summary">
        <article className="students-summary-card students-summary-primary">
          <div className="students-summary-icon"><Users size={21} /></div>
          <span>Total Students</span>
          <strong>{summary.total.toLocaleString('en-IN')}</strong>
          <small>All registered learners</small>
        </article>
        <article className="students-summary-card">
          <div className="students-summary-icon students-icon-green"><Activity size={21} /></div>
          <span>Active Learners</span>
          <strong>{summary.active.toLocaleString('en-IN')}</strong>
          <small>At least one test attempt</small>
        </article>
        <article className="students-summary-card">
          <div className="students-summary-icon students-icon-orange"><GraduationCap size={21} /></div>
          <span>Not Started</span>
          <strong>{summary.notStarted.toLocaleString('en-IN')}</strong>
          <small>No test attempts recorded</small>
        </article>
        <article className="students-summary-card">
          <div className="students-summary-icon students-icon-purple"><ClipboardList size={21} /></div>
          <span>Total Attempts</span>
          <strong>{summary.attempts.toLocaleString('en-IN')}</strong>
          <small>Across all registered students</small>
        </article>
      </section>

      {error && (
        <div className="students-error" role="alert">
          <strong>Students Load Error</strong>
          <span>{error}</span>
          <button type="button" onClick={loadStudents}>Try Again</button>
        </div>
      )}

      {actionError && (
        <div className="students-error" role="alert">
          <strong>Account Status Error</strong>
          <span>{actionError}</span>
          <button type="button" onClick={() => setActionError('')}>Dismiss</button>
        </div>
      )}

      {/* Directory, Search and Filters */}
      <section className="students-directory-panel">
        <div className="students-directory-heading">
          <div>
            <span className="students-section-kicker">LEARNER DIRECTORY</span>
            <h2>Registered Students</h2>
            <p>Student profile और उनके test attempts देखने के लिए View Details चुनें।</p>
          </div>
          <span className="students-result-count">
            {loading ? 'Loading...' : `${filteredStudents.length} of ${students.length} students`}
          </span>
        </div>

        <div className="students-toolbar">
          <div className="students-search">
            <Search size={18} />
            <input
              type="search"
              placeholder="Name, Email या Mobile Number से खोजें..."
              value={search}
              onChange={(event) => setSearch(event.target.value)}
              aria-label="Search students"
            />
            {search && (
              <button type="button" onClick={() => setSearch('')} aria-label="Clear search">
                <X size={16} />
              </button>
            )}
          </div>

          <div className="students-filter-group" aria-label="Filter students">
            <button
              type="button"
              className={filter === 'all' ? 'active' : ''}
              onClick={() => setFilter('all')}
            >
              All <span>{students.length}</span>
            </button>
            <button
              type="button"
              className={filter === 'attempted' ? 'active' : ''}
              onClick={() => setFilter('attempted')}
            >
              Active <span>{summary.active}</span>
            </button>
            <button
              type="button"
              className={filter === 'not-started' ? 'active' : ''}
              onClick={() => setFilter('not-started')}
            >
              Not Started <span>{summary.notStarted}</span>
            </button>
          </div>
        </div>

        <div
          className="students-toolbar"
          style={{ marginTop: 10, paddingTop: 10, borderTop: '1px solid var(--admin-border)' }}
        >
          <div className="students-filter-group" aria-label="Filter by account status">
            <button
              type="button"
              className={accountFilter === 'all' ? 'active' : ''}
              onClick={() => setAccountFilter('all')}
            >
              All Accounts <span>{summary.total}</span>
            </button>
            <button
              type="button"
              className={accountFilter === 'active' ? 'active' : ''}
              onClick={() => setAccountFilter('active')}
            >
              Active Account <span>{summary.activeAccounts}</span>
            </button>
            <button
              type="button"
              className={accountFilter === 'blocked' ? 'active' : ''}
              onClick={() => setAccountFilter('blocked')}
            >
              Blocked <span>{summary.blocked}</span>
            </button>
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
            <label
              htmlFor="students-sort-select"
              style={{ fontSize: 12, fontWeight: 700, color: 'var(--admin-muted)' }}
            >
              Sort by
            </label>
            <select
              id="students-sort-select"
              value={sortBy}
              onChange={(event) => setSortBy(event.target.value as StudentSort)}
              style={{
                padding: '7px 11px',
                borderRadius: 9,
                border: '1px solid var(--admin-input-border)',
                background: 'var(--admin-surface)',
                color: 'var(--admin-text)',
                fontSize: 13,
                fontWeight: 600,
              }}
            >
              <option value="newest">Newest Registered</option>
              <option value="most_attempts">Most Attempts</option>
              <option value="name">Name (A–Z)</option>
            </select>
            {(search || filter !== 'all' || accountFilter !== 'all' || sortBy !== 'newest') && (
              <button
                type="button"
                className="students-reset-button"
                onClick={() => {
                  setSearch('')
                  setFilter('all')
                  setAccountFilter('all')
                  setSortBy('newest')
                }}
              >
                Reset
              </button>
            )}
          </div>
        </div>

        {loading ? (
          <div className="students-state">
            <RefreshCw size={25} className="students-spin" />
            <strong>Students Load हो रहे हैं...</strong>
            <span>Supabase से registered student records प्राप्त किए जा रहे हैं।</span>
          </div>
        ) : filteredStudents.length === 0 ? (
          <div className="students-state">
            <Users size={29} />
            <strong>{students.length === 0 ? 'अभी कोई Student Registered नहीं है।' : 'कोई Student नहीं मिला।'}</strong>
            <span>
              {students.length === 0
                ? 'नया student register होने पर उसकी जानकारी यहाँ दिखाई देगी।'
                : 'Search या Filter बदलकर दोबारा देखें।'}
            </span>
            {(search || filter !== 'all' || accountFilter !== 'all') && (
              <button
                type="button"
                className="students-reset-button"
                onClick={() => {
                  setSearch('')
                  setFilter('all')
                  setAccountFilter('all')
                  setSortBy('newest')
                }}
              >
                Clear Search & Filters
              </button>
            )}
          </div>
        ) : (
          <div className="students-table-scroll">
            <table className="students-table">
              <thead>
                <tr>
                  <th>Student</th>
                  <th>Contact Details</th>
                  <th>Registered On</th>
                  <th>Test Attempts</th>
                  <th>Activity</th>
                  <th>Account Status</th>
                  <th>Profile</th>
                </tr>
              </thead>
              <tbody>
                {filteredStudents.map((student) => {
                  const attemptCount = Number(student.total_attempts ?? 0)
                  const hasAttempted = attemptCount > 0

                  return (
                    <tr key={student.student_id}>
                      <td>
                        <div className="students-name-cell">
                          <span className="students-avatar">
                            {(student.full_name || student.email || 'S').trim().charAt(0).toUpperCase()}
                          </span>
                          <div>
                            <strong>{student.full_name || 'Name Not Available'}</strong>
                            <small>
                              ID: {student.student_code || `${student.student_id.slice(0, 8)}...`}
                            </small>
                          </div>
                        </div>
                      </td>
                      <td>
                        <div className="students-contact-cell">
                          <span><Mail size={13} /> {student.email || 'Email not available'}</span>
                          <span><Phone size={13} /> {student.mobile_number || 'Mobile not available'}</span>
                        </div>
                      </td>
                      <td>
                        <span className="students-date-cell">
                          <CalendarDays size={14} /> {formatDate(student.registered_at)}
                        </span>
                      </td>
                      <td>
                        <strong className="students-attempt-number">{attemptCount}</strong>
                      </td>
                      <td>
                        <span className={`students-activity-badge ${hasAttempted ? 'is-active' : 'is-new'}`}>
                          <span />
                          {hasAttempted ? 'Active' : 'Not Started'}
                        </span>
                      </td>
                      <td>
                        <span
                          style={{
                            display: 'inline-flex',
                            alignItems: 'center',
                            padding: '5px 10px',
                            borderRadius: '999px',
                            fontSize: '12px',
                            fontWeight: 700,
                            background: student.account_status === 'blocked' ? 'var(--tk-danger-bg)' : 'var(--tk-success-bg)',
                            color: student.account_status === 'blocked' ? 'var(--tk-danger-text)' : 'var(--tk-success-text)',
                          }}
                        >
                          {student.account_status === 'blocked' ? 'Blocked' : 'Active'}
                        </span>
                      </td>
                      <td>
                        <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap', alignItems: 'center' }}>
                          <button
                            className="students-view-button"
                            type="button"
                            onClick={() => loadAttempts(student)}
                          >
                            <Eye size={15} /> View Details
                          </button>
                          {student.account_status === 'blocked' && (
                            <button
                              type="button"
                              className="students-view-button"
                              disabled={statusUpdatingId === student.student_id}
                              onClick={() => void toggleAccountStatus(student)}
                              style={{ background: 'var(--tk-success-bg)', color: 'var(--tk-success-text)' }}
                            >
                              <ShieldCheck size={15} />
                              {statusUpdatingId === student.student_id ? 'Updating...' : 'Unblock'}
                            </button>
                          )}
                        </div>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </section>

      {/* Selected Student Profile and Attempt History */}
      {selectedStudent && (
        <section className="students-details-panel">
          <div className="students-details-heading">
            <div>
              <span className="students-section-kicker">
                STUDENT PROFILE · {selectedStudent.student_code || `${selectedStudent.student_id.slice(0, 8)}...`}
              </span>
              <h2>{selectedStudent.full_name || 'Name Not Available'}</h2>
              <p>इस Student की registration details और test history</p>
            </div>
            <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
              {attempts.length > 0 && (
                <button
                  type="button"
                  className="students-close-button"
                  onClick={exportStudentReportCSV}
                  style={{ background: 'var(--tk-success-bg)', color: 'var(--tk-success-text)' }}
                >
                  <FileSpreadsheet size={16} /> Export Report CSV
                </button>
              )}
              {selectedStudent.account_status === 'blocked' ? (
                <button
                  type="button"
                  className="students-close-button"
                  disabled={statusUpdatingId === selectedStudent.student_id}
                  onClick={() => void toggleAccountStatus(selectedStudent)}
                  style={{ background: 'var(--tk-success-bg)', color: 'var(--tk-success-text)' }}
                >
                  <ShieldCheck size={16} />
                  {statusUpdatingId === selectedStudent.student_id ? 'Updating...' : 'Unblock Account'}
                </button>
              ) : confirmingBlockId === selectedStudent.student_id ? (
                <>
                  <button
                    type="button"
                    className="students-close-button"
                    disabled={statusUpdatingId === selectedStudent.student_id}
                    onClick={() => void toggleAccountStatus(selectedStudent)}
                    style={{ background: '#dc2626', color: '#ffffff' }}
                  >
                    <ShieldBan size={16} />
                    {statusUpdatingId === selectedStudent.student_id ? 'Blocking...' : 'Confirm Block?'}
                  </button>
                  <button
                    type="button"
                    className="students-close-button"
                    disabled={statusUpdatingId === selectedStudent.student_id}
                    onClick={() => setConfirmingBlockId(null)}
                  >
                    Cancel
                  </button>
                </>
              ) : (
                <button
                  type="button"
                  className="students-close-button"
                  disabled={statusUpdatingId === selectedStudent.student_id}
                  onClick={() => setConfirmingBlockId(selectedStudent.student_id)}
                  style={{ background: 'var(--tk-danger-bg)', color: 'var(--tk-danger-text)' }}
                >
                  <ShieldBan size={16} /> Block Account
                </button>
              )}
              {selectedStudent.email && (
                <button
                  type="button"
                  className="students-close-button"
                  disabled={resettingPasswordId === selectedStudent.student_id}
                  onClick={() => void sendPasswordReset(selectedStudent)}
                  title="Student के Email पर Password Reset Link भेजें"
                >
                  <KeyRound size={16} />
                  {resettingPasswordId === selectedStudent.student_id ? 'Sending...' : 'Send Password Reset'}
                </button>
              )}
              <button className="students-close-button" type="button" onClick={closeStudentDetails}>
                <X size={17} /> Close Details
              </button>
            </div>
          </div>

          <div className="students-profile-grid">
            <div><span><Mail size={14} /> Email Address</span><strong>{selectedStudent.email || '—'}</strong></div>
            <div><span><Phone size={14} /> Mobile Number</span><strong>{selectedStudent.mobile_number || '—'}</strong></div>
            <div><span><CalendarDays size={14} /> Registration Date</span><strong>{formatDate(selectedStudent.registered_at)}</strong></div>
            <div><span><ClipboardList size={14} /> Total Attempts</span><strong>{Number(selectedStudent.total_attempts ?? 0)}</strong></div>
          </div>

          {!attemptLoading && studentStats.submittedCount > 0 && (
            <div className="students-profile-grid" style={{ marginTop: 12 }}>
              <div><span>Submitted Tests</span><strong>{studentStats.submittedCount}</strong></div>
              <div><span>Average Score</span><strong>{studentStats.avgScorePct !== null ? `${studentStats.avgScorePct.toFixed(1)}%` : '—'}</strong></div>
              <div><span>Best Score</span><strong>{studentStats.bestScorePct !== null ? `${studentStats.bestScorePct.toFixed(1)}%` : '—'}</strong></div>
              <div><span>Overall Accuracy</span><strong>{studentStats.accuracyPct !== null ? `${studentStats.accuracyPct.toFixed(1)}%` : '—'}</strong></div>
            </div>
          )}

          <div className="students-attempt-heading">
            <div>
              <h3>Test Attempts & Results</h3>
              <p>Latest attempts पहले दिखाई जाएँगे।</p>
            </div>
            <span>
              {attempts.length > ATTEMPTS_PAGE_SIZE
                ? `${(currentAttemptPage - 1) * ATTEMPTS_PAGE_SIZE + 1}–${Math.min(currentAttemptPage * ATTEMPTS_PAGE_SIZE, attempts.length)} of ${attempts.length} Records`
                : `${attempts.length} Records`}
            </span>
          </div>

          {attemptLoading ? (
            <div className="students-state students-compact-state">
              <RefreshCw size={22} className="students-spin" />
              <strong>Test history Load हो रही है...</strong>
            </div>
          ) : attemptError ? (
            <div className="students-error" role="alert">
              <strong>Test History Load Error</strong>
              <span>{attemptError}</span>
              <button type="button" onClick={() => loadAttempts(selectedStudent)}>Try Again</button>
            </div>
          ) : attempts.length === 0 ? (
            <div className="students-state students-compact-state">
              <ClipboardList size={25} />
              <strong>इस Student का कोई Test Attempt नहीं मिला।</strong>
              <span>Test attempt होने के बाद उसकी history यहाँ दिखाई देगी।</span>
            </div>
          ) : (
            <div className="students-table-scroll">
              <table className="students-table students-attempts-table">
                <thead>
                  <tr>
                    <th>Test Name</th>
                    <th>Status</th>
                    <th>Score</th>
                    <th>Correct</th>
                    <th>Wrong</th>
                    <th>Unanswered</th>
                    <th>Time Taken</th>
                    <th>Submitted</th>
                  </tr>
                </thead>
                <tbody>
                  {paginatedAttempts.map((attempt) => (
                    <tr key={attempt.id}>
                      <td><strong>{attempt.tests?.title_hi || attempt.tests?.title_en || attempt.tests?.title || 'Test'}</strong></td>
                      <td>
                        <span className={`students-attempt-status ${attempt.status === 'submitted' ? 'is-submitted' : 'is-progress'}`}>
                          {attempt.status || 'Unknown'}
                        </span>
                      </td>
                      <td><strong>{Number(attempt.obtained_marks ?? 0)} / {Number(attempt.total_marks ?? 0)}</strong></td>
                      <td className="students-correct-value">{attempt.correct_answers ?? 0}</td>
                      <td className="students-wrong-value">{attempt.wrong_answers ?? 0}</td>
                      <td>{attempt.unanswered_questions ?? 0}</td>
                      <td>{formatTime(attempt.time_taken_seconds)}</td>
                      <td>{formatDate(attempt.submitted_at)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {attempts.length > ATTEMPTS_PAGE_SIZE && (
                <div
                  style={{
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'space-between',
                    gap: 12,
                    padding: '12px 14px',
                    borderTop: '1px solid var(--admin-border)',
                    flexWrap: 'wrap',
                  }}
                >
                  <span style={{ fontSize: 13, fontWeight: 600, color: 'var(--admin-muted)' }}>
                    Page {currentAttemptPage} of {totalAttemptPages} ({attempts.length} total attempts)
                  </span>
                  <div style={{ display: 'flex', gap: 8 }}>
                    <button
                      type="button"
                      className="students-reset-button"
                      disabled={currentAttemptPage <= 1}
                      onClick={() => setAttemptsPage((prev) => Math.max(1, prev - 1))}
                    >
                      Previous
                    </button>
                    <button
                      type="button"
                      className="students-reset-button"
                      disabled={currentAttemptPage >= totalAttemptPages}
                      onClick={() => setAttemptsPage((prev) => Math.min(totalAttemptPages, prev + 1))}
                    >
                      Next
                    </button>
                  </div>
                </div>
              )}
            </div>
          )}

          {accountHistory.length > 0 && (
            <>
              <div className="students-attempt-heading" style={{ marginTop: 22 }}>
                <div>
                  <h3>Account Action History</h3>
                  <p>Block / Unblock और moderation का audit log।</p>
                </div>
                <span>{accountHistory.length} Records</span>
              </div>
              <div className="students-table-wrapper">
                <table className="students-table">
                  <thead>
                    <tr>
                      <th>Action</th>
                      <th>Reason</th>
                      <th>Date</th>
                    </tr>
                  </thead>
                  <tbody>
                    {accountHistory.map((row) => (
                      <tr key={row.id}>
                        <td><strong>{row.action}</strong></td>
                        <td>{row.reason || '—'}</td>
                        <td>{formatDate(row.created_at)}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </>
          )}
        </section>
      )}
    </div>
  )
}