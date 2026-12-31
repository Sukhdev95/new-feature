
import { useEffect, useState } from 'react'
import { supabase } from '../lib/supabase'
import {
  Users,
  ClipboardCheck,
  TrendingUp,
  Trophy,
  RefreshCw,
  Target,
  FileSpreadsheet,
  BarChart3,
} from 'lucide-react'

// Analytics के लिए Data Structure
type Attempt = {
  id: string
  user_id: string
  test_id: string
  obtained_marks: number | null
  total_marks: number | null
  correct_answers: number | null
  wrong_answers: number | null
  unanswered_questions: number | null
  submitted_at: string | null
  status: string
  tests: {
    title: string
    title_hi: string | null
    title_en: string | null
  } | null
}

type StudentPerformance = {
  user_id: string
  student_code?: string | null
  student_name: string
  mobile_number: string
  attempts: number
  totalPercentage: number
  averagePercentage: number
}

export default function AnalyticsPage() {
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [totalStudents, setTotalStudents] = useState(0)
  const [attempts, setAttempts] = useState<Attempt[]>([])
  // Student ID से Profile Details दिखाने के लिए Cache
  const [studentProfiles, setStudentProfiles] = useState<
    Record<string, { full_name: string | null; mobile_number: string | null; student_code?: string | null }>
  >({})

  // Report Filters के लिए State
  const [startDate, setStartDate] = useState('')
  const [endDate, setEndDate] = useState('')
  const [selectedTestId, setSelectedTestId] = useState('all')
  const [studentSearch, setStudentSearch] = useState('')
  const [notice, setNotice] = useState('')

  // Analytics के सभी Data Supabase से प्राप्त करें
  async function loadAnalytics() {
    setLoading(true)
    setError('')

    try {
      // कुल Registered Students
      const { count, error: studentError } = await supabase
        .from('profiles')
        .select('*', { count: 'exact', head: true })

      if (studentError) throw studentError

      // सभी Submitted Attempts को Pagination से Load करें।
      // इससे 2,000 Records की पुरानी Hard Limit हट जाती है।
      const pageSize = 1000
      let offset = 0
      let totalAttempts = 0
      const attemptData: Attempt[] = []

      do {
        const { data: pageData, count, error: attemptError } = await supabase
          .from('test_attempts')
          .select(`
            id,
            user_id,
            test_id,
            obtained_marks,
            total_marks,
            correct_answers,
            wrong_answers,
            unanswered_questions,
            submitted_at,
            status,
            tests (
              title,
              title_hi,
              title_en
            )
          `, { count: 'exact' })
          .eq('status', 'submitted')
          .not('submitted_at', 'is', null)
          .order('submitted_at', { ascending: false })
          .range(offset, offset + pageSize - 1)

        if (attemptError) throw attemptError

        const pageRows = (pageData ?? []) as unknown as Attempt[]
        if (offset === 0) totalAttempts = count ?? pageRows.length

        attemptData.push(...pageRows)

        // Server की configured row limit 1,000 से कम हो तब भी अगला Batch पढ़ें
        if (pageRows.length === 0) break
        offset += pageRows.length
      } while (offset < totalAttempts)

      // केवल रिपोर्ट में मौजूद Students के Profiles छोटे Batches में लोड करें
      const userIds = Array.from(
        new Set(attemptData.map((attempt) => attempt.user_id).filter((id): id is string => Boolean(id))),
      )
      const profileMap: Record<
        string,
        { full_name: string | null; mobile_number: string | null; student_code?: string | null }
      > = {}

      for (let index = 0; index < userIds.length; index += 100) {
        const batchIds = userIds.slice(index, index + 100)
        const withCode = await supabase
          .from('profiles')
          .select('id, full_name, mobile_number, student_code')
          .in('id', batchIds)

        let profiles: { id: string; full_name: string | null; mobile_number: string | null; student_code?: string | null }[] | null = null
        if (withCode.error) {
          const fallback = await supabase
            .from('profiles')
            .select('id, full_name, mobile_number')
            .in('id', batchIds)
          if (fallback.error) throw fallback.error
          profiles = fallback.data
        } else {
          profiles = withCode.data
        }

        ;(profiles ?? []).forEach((profile) => {
          profileMap[profile.id] = {
            full_name: profile.full_name,
            mobile_number: profile.mobile_number,
            student_code: profile.student_code ?? null,
          }
        })
      }

      setTotalStudents(count ?? 0)
      setAttempts(attemptData)
      setStudentProfiles(profileMap)

    } catch (err) {
      console.error('Analytics Load Error:', err)
      setError(
        err instanceof Error
          ? err.message
          : 'Analytics Data Load नहीं हो पाया।',
      )
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    let active = true
    Promise.resolve().then(() => {
      if (active) void loadAnalytics()
    })
    return () => { active = false }
  }, [])

  // Filter किए गए Reports को CSV File में Export करें
  const exportCSV = () => {
    if (filteredAttempts.length === 0) {
      setNotice('Export करने के लिए कोई Report उपलब्ध नहीं है।')
      return
    }
    setNotice('')

    // CSV में जाने वाले सभी Columns
    const headers = [
      'Student Name',
      'Student Mobile',
      'Student ID',
      'Test',
      'Obtained Marks',
      'Total Marks',
      'Correct Answers',
      'Wrong Answers',
      'Unanswered Questions',
      'Submission Date',
    ]

    // CSV Value को सुरक्षित Format करें
    const escapeCSV = (value: string | number) => {
      const text = String(value ?? '')
      return `"${text.replace(/"/g, '""')}"`
    }

    // प्रत्येक Attempt की Row तैयार करें
    const rows = filteredAttempts.map((attempt) => [
      attempt.user_id ? (studentProfiles[attempt.user_id]?.full_name ?? 'Name not available') : 'Deleted Student',
      attempt.user_id ? (studentProfiles[attempt.user_id]?.mobile_number ?? '') : '',
      attempt.user_id ? (studentProfiles[attempt.user_id]?.student_code || attempt.user_id) : 'deleted',
      attempt.tests?.title_hi || attempt.tests?.title_en || attempt.tests?.title || 'Unknown Test',
      Number(attempt.obtained_marks ?? 0),
      Number(attempt.total_marks ?? 0),
      Number(attempt.correct_answers ?? 0),
      Number(attempt.wrong_answers ?? 0),
      Number(attempt.unanswered_questions ?? 0),
      attempt.submitted_at
        ? new Date(attempt.submitted_at).toLocaleString('en-IN')
        : '',
    ])

    // UTF-8 BOM Excel में Hindi/Unicode Text सही दिखाने में मदद करता है
    const csvContent = [
      headers.map(escapeCSV).join(','),
      ...rows.map((row) => row.map(escapeCSV).join(',')),
    ].join('\r\n')

    const blob = new Blob(
      ['\uFEFF' + csvContent],
      { type: 'text/csv;charset=utf-8;' },
    )

    // CSV File Download कराएँ
    const url = URL.createObjectURL(blob)
    const link = document.createElement('a')

    link.href = url
    link.download = `TestKosh_Analytics_${new Date()
      .toISOString()
      .slice(0, 10)}.csv`

    document.body.appendChild(link)
    link.click()
    document.body.removeChild(link)

    URL.revokeObjectURL(url)
  }

  // Top Performing Students Leaderboard को CSV में Export करें
  const exportLeaderboardCSV = () => {
    if (filteredTopStudents.length === 0) {
      setNotice('Export करने के लिए कोई Leaderboard Data उपलब्ध नहीं है।')
      return
    }
    setNotice('')
    const escapeCSV = (value: string | number) => `"${String(value ?? '').replace(/"/g, '""')}"`
    const headers = ['Rank', 'Student Name', 'Mobile', 'Student ID', 'Total Attempts', 'Average Score (%)']
    const rows = filteredTopStudents.map((student, idx) => [
      idx + 1,
      student.student_name,
      student.mobile_number || '',
      student.student_code || student.user_id,
      student.attempts,
      student.averagePercentage.toFixed(2),
    ])
    const csvContent = [
      headers.map(escapeCSV).join(','),
      ...rows.map((row) => row.map(escapeCSV).join(',')),
    ].join('\r\n')
    const url = URL.createObjectURL(new Blob(['\uFEFF' + csvContent], { type: 'text/csv;charset=utf-8;' }))
    const link = document.createElement('a')
    link.href = url
    link.download = `TestKosh_Leaderboard_${new Date().toISOString().slice(0, 10)}.csv`
    document.body.appendChild(link)
    link.click()
    document.body.removeChild(link)
    URL.revokeObjectURL(url)
  }

  // Test-Wise Performance Breakdown को CSV में Export करें
  const exportTestBreakdownCSV = () => {
    if (testBreakdown.length === 0) {
      setNotice('Export करने के लिए कोई Test Performance Data उपलब्ध नहीं है।')
      return
    }
    setNotice('')
    const escapeCSV = (value: string | number) => `"${String(value ?? '').replace(/"/g, '""')}"`
    const headers = ['Test', 'Attempts', 'Average Score (%)', 'Best Score (%)', 'Avg Accuracy (%)']
    const rows = testBreakdown.map((item) => [
      item.title,
      item.attempts,
      item.avgPct.toFixed(2),
      item.bestPct.toFixed(2),
      item.accuracy.toFixed(2),
    ])
    const csvContent = [
      headers.map(escapeCSV).join(','),
      ...rows.map((row) => row.map(escapeCSV).join(',')),
    ].join('\r\n')
    const url = URL.createObjectURL(new Blob(['\uFEFF' + csvContent], { type: 'text/csv;charset=utf-8;' }))
    const link = document.createElement('a')
    link.href = url
    link.download = `TestKosh_Test_Breakdown_${new Date().toISOString().slice(0, 10)}.csv`
    document.body.appendChild(link)
    link.click()
    document.body.removeChild(link)
    URL.revokeObjectURL(url)
  }

  // Date को YYYY-MM-DD Format में बदलें (Local Date के अनुसार)
  const getLocalDateKey = (dateString: string) => {
    const date = new Date(dateString)

    const year = date.getFullYear()
    const month = String(date.getMonth() + 1).padStart(2, '0')
    const day = String(date.getDate()).padStart(2, '0')

    return `${year}-${month}-${day}`
  }

  const applyDatePreset = (preset: 'today' | '7d' | '30d' | 'all') => {
    if (preset === 'all') {
      setStartDate('')
      setEndDate('')
      return
    }
    const today = new Date()
    const endKey = getLocalDateKey(today.toISOString())
    const start = new Date(today)
    if (preset === '7d') start.setDate(today.getDate() - 6)
    if (preset === '30d') start.setDate(today.getDate() - 29)
    setStartDate(getLocalDateKey(start.toISOString()))
    setEndDate(endKey)
  }

  // Test, Date और Student Search के अनुसार Attempts Filter करें
  const filteredAttempts = attempts.filter((attempt) => {
    const testMatch =
      selectedTestId === 'all' || attempt.test_id === selectedTestId

    const attemptDate = attempt.submitted_at
      ? getLocalDateKey(attempt.submitted_at)
      : ''

    const startMatch = !startDate || attemptDate >= startDate
    const endMatch = !endDate || attemptDate <= endDate

    const profile = attempt.user_id ? studentProfiles[attempt.user_id] : undefined
    const searchText = studentSearch.trim().toLowerCase()
    const studentMatch =
      !searchText ||
      (attempt.user_id ?? 'deleted student').toLowerCase().includes(searchText) ||
      (profile?.student_code ?? '').toLowerCase().includes(searchText) ||
      (profile?.full_name ?? '').toLowerCase().includes(searchText) ||
      (profile?.mobile_number ?? '').toLowerCase().includes(searchText)

    return testMatch && startMatch && endMatch && studentMatch
  })

  // उपलब्ध Tests की सूची
  const testOptions = Array.from(
    new Map(
      attempts.map((attempt) => [
        attempt.test_id,
        attempt.tests?.title_hi || attempt.tests?.title_en || attempt.tests?.title || 'Unknown Test',
      ]),
    ).entries(),
  )

  // Filtered Data से Top 10 Students निकालें
  const studentMap = new Map<string, StudentPerformance>()

  filteredAttempts.forEach((attempt) => {
    if (!attempt.user_id) return

    const obtained = Number(attempt.obtained_marks ?? 0)
    const total = Number(attempt.total_marks ?? 0)
    const percentage = total > 0 ? (obtained / total) * 100 : 0

    const existing = studentMap.get(attempt.user_id)

    if (existing) {
      existing.attempts += 1
      existing.totalPercentage += percentage
      existing.averagePercentage =
        existing.totalPercentage / existing.attempts
    } else {
      studentMap.set(attempt.user_id, {
        user_id: attempt.user_id,
        student_code: studentProfiles[attempt.user_id]?.student_code ?? null,
        student_name:
          studentProfiles[attempt.user_id]?.full_name || 'Name not available',
        mobile_number: studentProfiles[attempt.user_id]?.mobile_number || '',
        attempts: 1,
        totalPercentage: percentage,
        averagePercentage: percentage,
      })
    }
  })

  const filteredTopStudents = Array.from(studentMap.values())
    .sort((a, b) => b.averagePercentage - a.averagePercentage)
    .slice(0, 10)

    // Average Score निकालें
  const averageScore =
    filteredAttempts.length > 0
      ? filteredAttempts.reduce((sum, item) => {
          const total = Number(item.total_marks ?? 0)
          const obtained = Number(item.obtained_marks ?? 0)
          return sum + (total > 0 ? (obtained / total) * 100 : 0)
        }, 0) / filteredAttempts.length
      : 0

  // चुने हुए Filters के अनुसार कुल Correct Answers
  const totalCorrect = filteredAttempts.reduce(
    (sum, item) => sum + Number(item.correct_answers ?? 0),
    0,
  )

  // Test-Wise Performance Breakdown तैयार करें
  const testSummaryMap = new Map<
    string,
    {
      testId: string
      title: string
      attempts: number
      totalPct: number
      bestPct: number
      totalCorrect: number
      totalWrong: number
    }
  >()

  filteredAttempts.forEach((attempt) => {
    const key = attempt.test_id || 'unknown'
    const title = attempt.tests?.title_hi || attempt.tests?.title_en || attempt.tests?.title || 'Unknown Test'
    const total = Number(attempt.total_marks ?? 0)
    const obtained = Number(attempt.obtained_marks ?? 0)
    const pct = total > 0 ? (obtained / total) * 100 : 0
    const correct = Number(attempt.correct_answers ?? 0)
    const wrong = Number(attempt.wrong_answers ?? 0)

    const existing = testSummaryMap.get(key)
    if (existing) {
      existing.attempts += 1
      existing.totalPct += pct
      existing.bestPct = Math.max(existing.bestPct, pct)
      existing.totalCorrect += correct
      existing.totalWrong += wrong
    } else {
      testSummaryMap.set(key, {
        testId: key,
        title,
        attempts: 1,
        totalPct: pct,
        bestPct: pct,
        totalCorrect: correct,
        totalWrong: wrong,
      })
    }
  })

  const testBreakdown = Array.from(testSummaryMap.values())
    .map((item) => {
      const answered = item.totalCorrect + item.totalWrong
      return {
        ...item,
        avgPct: item.attempts > 0 ? item.totalPct / item.attempts : 0,
        accuracy: answered > 0 ? (item.totalCorrect / answered) * 100 : 0,
      }
    })
    .sort((a, b) => b.attempts - a.attempts)

  const cards = [
    {
      title: 'Total Students',
      value: totalStudents,
      icon: Users,
    },
    {
      title: 'Total Attempts',
      value: filteredAttempts.length,
      icon: ClipboardCheck,
    },
    {
      title: 'Average Score',
      value: `${averageScore.toFixed(1)}%`,
      icon: TrendingUp,
    },
    {
      title: 'Correct Answers',
      value: totalCorrect,
      icon: Target,
    },
  ]

  if (loading) {
    return <div className="analytics-page analytics-loading">Analytics Loading...</div>
  }

  return (
    <div className="analytics-page">
      {/* Page Heading */}
      <div className="analytics-heading" style={styles.heading}>
        <div>
          <span className="analytics-kicker">TESTKOSH REPORT CENTER</span>
          <h2 style={{ margin: 0 }}>Student Performance Analytics</h2>
          <p className="analytics-intro">Student performance, subject-based test results और test activity का overview</p>
          <p style={{ color: 'var(--admin-muted)' }}>
            विद्यार्थियों के Test और Performance की रिपोर्ट
          </p>
        </div>

        <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap' }}>
          {/* CSV Report Download Button */}
          <button
            style={styles.exportButton}
            onClick={exportCSV}
          >
            <FileSpreadsheet size={16} /> Export CSV
          </button>

          {/* Analytics Data Refresh Button */}
          <button style={styles.refreshButton} onClick={loadAnalytics}>
            <RefreshCw size={16} /> Refresh
          </button>
        </div>
      </div>

      {/* Error & Notice Messages */}
      {error && (
        <div style={styles.error}>
          {error}
        </div>
      )}
      {notice && (
        <div
          style={{
            background: 'var(--admin-surface-soft)',
            color: 'var(--admin-text)',
            border: '1px solid var(--admin-border)',
            padding: '10px 14px',
            borderRadius: 8,
            marginBottom: 16,
            fontSize: 13,
          }}
        >
          {notice}
        </div>
      )}

      {/* Date और Test Filters */}
<section className="analytics-filter-panel" style={styles.filterPanel}>
  <div style={{ width: '100%', display: 'flex', flexWrap: 'wrap', alignItems: 'center', gap: 8 }}>
    <span style={{ fontSize: 12, fontWeight: 700, color: 'var(--admin-muted)' }}>Quick Range:</span>
    <button type="button" style={styles.presetButton} onClick={() => applyDatePreset('today')}>Today</button>
    <button type="button" style={styles.presetButton} onClick={() => applyDatePreset('7d')}>Last 7 Days</button>
    <button type="button" style={styles.presetButton} onClick={() => applyDatePreset('30d')}>Last 30 Days</button>
    <button type="button" style={styles.presetButton} onClick={() => applyDatePreset('all')}>All Time</button>
  </div>
  <div>
    <label style={styles.filterLabel}>Start Date</label>
    <input
      type="date"
      value={startDate}
      max={endDate || undefined}
      onChange={(e) => setStartDate(e.target.value)}
      style={styles.filterInput}
    />
  </div>

  <div>
    <label style={styles.filterLabel}>End Date</label>
    <input
      type="date"
      value={endDate}
      min={startDate || undefined}
      onChange={(e) => setEndDate(e.target.value)}
      style={styles.filterInput}
    />
  </div>

  <div>
    <label style={styles.filterLabel}>Select Test</label>
    <select
      value={selectedTestId}
      onChange={(e) => setSelectedTestId(e.target.value)}
      style={styles.filterInput}
    >
      <option value="all">All Tests</option>
      {testOptions.map(([id, title]) => (
        <option key={id} value={id}>{title}</option>
      ))}
    </select>
  </div>

  <div>
    <label style={styles.filterLabel}>Search Student</label>
    <input
      type="search"
      value={studentSearch}
      onChange={(e) => setStudentSearch(e.target.value)}
      placeholder="Name, mobile या Student ID"
      style={styles.filterInput}
    />
  </div>

  <button
    style={styles.resetButton}
    onClick={() => {
      setStartDate('')
      setEndDate('')
      setSelectedTestId('all')
      setStudentSearch('')
      setNotice('')
    }}
  >
    Reset Filters
  </button>
</section>

      {/* Statistics Cards */}
      <div className="analytics-card-grid" style={styles.cardGrid}>
        {cards.map((card) => {
          const Icon = card.icon

          return (
            <div className="analytics-stat-card" style={styles.card} key={card.title}>
              <Icon size={25} color="var(--tk-primary)" />
              <p style={{ color: 'var(--admin-muted)', marginBottom: 6 }}>
                {card.title}
              </p>
              <h2 style={{ margin: 0 }}>
                {typeof card.value === 'number'
                  ? card.value.toLocaleString('en-IN')
                  : card.value}
              </h2>
            </div>
          )
        })}
      </div>

      {/* Top Students Table */}
      <section className="analytics-data-panel" style={styles.panel}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 10, marginBottom: 14 }}>
          <h3 style={{ margin: 0 }}>
            <Trophy size={20} style={{ verticalAlign: 'middle', marginRight: 6 }} />
            Top Performing Students
          </h3>
          <button
            type="button"
            onClick={exportLeaderboardCSV}
            disabled={filteredTopStudents.length === 0}
            style={{ ...styles.exportButton, padding: '7px 12px', fontSize: 12, opacity: filteredTopStudents.length === 0 ? 0.5 : 1 }}
          >
            <FileSpreadsheet size={15} /> Export Leaderboard CSV
          </button>
        </div>

        {filteredTopStudents.length === 0 ? (
          <p style={{ color: 'var(--admin-muted)' }}>
            अभी कोई Submitted Test Result उपलब्ध नहीं है।
          </p>
        ) : (
          <div style={{ overflowX: 'auto' }}>
            <table style={styles.table}>
              <thead>
                <tr>
                  <th style={styles.th}>Rank</th>
                  <th style={styles.th}>Student Name</th>
                  <th style={styles.th}>Mobile</th>
                  <th style={styles.th}>Student ID</th>
                  <th style={styles.th}>Total Attempts</th>
                  <th style={styles.th}>Average Score</th>
                </tr>
              </thead>

              <tbody>
                {filteredTopStudents.map((student, index) => (
                  <tr key={student.user_id}>
                    <td style={styles.td}>#{index + 1}</td>
                    <td style={styles.td}>{student.student_name}</td>
                    <td style={styles.td}>{student.mobile_number || '-'}</td>
                    <td style={styles.td}>
                      {student.student_code || `${student.user_id.slice(0, 8)}...`}
                    </td>
                    <td style={styles.td}>{student.attempts}</td>
                    <td style={styles.td}>
                      {student.averagePercentage.toFixed(2)}%
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      {/* Test-Wise Performance Breakdown */}
      <section className="analytics-data-panel" style={styles.panel}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: 10, marginBottom: 14 }}>
          <h3 style={{ margin: 0 }}>
            <BarChart3 size={20} style={{ verticalAlign: 'middle', marginRight: 6 }} />
            Test-Wise Performance Breakdown
          </h3>
          <button
            type="button"
            onClick={exportTestBreakdownCSV}
            disabled={testBreakdown.length === 0}
            style={{ ...styles.exportButton, padding: '7px 12px', fontSize: 12, opacity: testBreakdown.length === 0 ? 0.5 : 1 }}
          >
            <FileSpreadsheet size={15} /> Export Breakdown CSV
          </button>
        </div>

        {testBreakdown.length === 0 ? (
          <p style={{ color: 'var(--admin-muted)' }}>
            चुने हुए फ़िल्टर के लिए कोई Test Performance उपलब्ध नहीं है।
          </p>
        ) : (
          <div style={{ overflowX: 'auto' }}>
            <table style={styles.table}>
              <thead>
                <tr>
                  <th style={styles.th}>Test</th>
                  <th style={styles.th}>Attempts</th>
                  <th style={styles.th}>Average Score</th>
                  <th style={styles.th}>Best Score</th>
                  <th style={styles.th}>Avg Accuracy</th>
                </tr>
              </thead>
              <tbody>
                {testBreakdown.slice(0, 15).map((item) => {
                  const clampedAvg = Math.max(0, Math.min(100, item.avgPct))
                  return (
                    <tr key={item.testId}>
                      <td style={styles.td}><strong>{item.title}</strong></td>
                      <td style={styles.td}>{item.attempts}</td>
                      <td style={styles.td}>
                        <div style={{ display: 'flex', alignItems: 'center', gap: 10, minWidth: 140 }}>
                          <div
                            style={{
                              flex: 1,
                              height: 8,
                              borderRadius: 99,
                              background: 'var(--admin-border)',
                              overflow: 'hidden',
                            }}
                          >
                            <div
                              style={{
                                width: `${clampedAvg}%`,
                                height: '100%',
                                background: 'var(--tk-primary)',
                                borderRadius: 99,
                              }}
                            />
                          </div>
                          <span style={{ fontWeight: 700, minWidth: 46 }}>
                            {item.avgPct.toFixed(1)}%
                          </span>
                        </div>
                      </td>
                      <td style={styles.td}>{item.bestPct.toFixed(1)}%</td>
                      <td style={styles.td}>{item.accuracy.toFixed(1)}%</td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </section>

      {/* Recent Test Attempts */}
      <section className="analytics-data-panel" style={styles.panel}>
        <h3>Recent Test Attempts</h3>

        {filteredAttempts.length === 0 ? (
          <p style={{ color: 'var(--admin-muted)' }}>
            अभी कोई Test Attempt उपलब्ध नहीं है।
          </p>
        ) : (
          <div style={{ overflowX: 'auto' }}>
            <table style={styles.table}>
              <thead>
                <tr>
                  <th style={styles.th}>Student</th>
                  <th style={styles.th}>Test</th>
                  <th style={styles.th}>Obtained Marks</th>
                  <th style={styles.th}>Correct</th>
                  <th style={styles.th}>Wrong</th>
                  <th style={styles.th}>Date</th>
                </tr>
              </thead>

              <tbody>
                {filteredAttempts.slice(0, 20).map((attempt) => (
                  <tr key={attempt.id}>
                    <td style={styles.td}>
                      {attempt.user_id ? (studentProfiles[attempt.user_id]?.full_name || 'Name not available') : 'Deleted Student'}
                    </td>
                    <td style={styles.td}>
                      {attempt.tests?.title_hi || attempt.tests?.title_en || attempt.tests?.title || 'Unknown Test'}
                    </td>
                    <td style={styles.td}>
                      {Number(attempt.obtained_marks ?? 0)} /{' '}
                      {Number(attempt.total_marks ?? 0)}
                    </td>
                    <td style={styles.td}>
                      {attempt.correct_answers ?? 0}
                    </td>
                    <td style={styles.td}>
                      {attempt.wrong_answers ?? 0}
                    </td>
                    <td style={styles.td}>
                      {attempt.submitted_at
                        ? new Date(attempt.submitted_at).toLocaleDateString('en-IN')
                        : '-'}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  )
}

// Page की Styling
const styles: Record<string, React.CSSProperties> = {
  heading: {
    display: 'flex',
    justifyContent: 'space-between',
    alignItems: 'center',
    flexWrap: 'wrap',
    gap: 15,
    marginBottom: 24,
  },
  filterPanel: {
  display: 'flex',
  alignItems: 'end',
  flexWrap: 'wrap',
  gap: 16,
  background: 'var(--admin-surface)',
  padding: 20,
  borderRadius: 12,
  border: '1px solid var(--admin-border)',
  marginBottom: 24,
},

filterLabel: {
  display: 'block',
  fontSize: 13,
  fontWeight: 600,
  color: 'var(--admin-muted)',
  marginBottom: 7,
},

filterInput: {
  padding: '10px 12px',
  border: '1px solid var(--admin-input-border)',
  borderRadius: 7,
  minWidth: 180,
  background: 'var(--admin-surface)',
  color: 'var(--admin-text)',
},

resetButton: {
  padding: '10px 16px',
  background: 'var(--tk-surface-soft)',
  color: 'var(--tk-text)',
  border: 'none',
  borderRadius: 7,
  cursor: 'pointer',
},
presetButton: {
  padding: '6px 12px',
  background: 'var(--admin-surface-soft)',
  color: 'var(--admin-text)',
  border: '1px solid var(--admin-border)',
  borderRadius: 999,
  fontSize: 12,
  fontWeight: 700,
  cursor: 'pointer',
},
  refreshButton: {
    display: 'flex',
    alignItems: 'center',
    gap: 8,
    padding: '10px 16px',
    background: 'var(--tk-surface-raised)',
    color: 'var(--tk-text)',
    border: 'none',
    borderRadius: 8,
    cursor: 'pointer',
  },
  // CSV Export Button की Styling
  exportButton: {
    display: 'flex',
    alignItems: 'center',
    gap: 8,
    padding: '10px 16px',
    background: 'var(--tk-success-bg)',
    color: 'var(--tk-text)',
    border: 'none',
    borderRadius: 8,
    cursor: 'pointer',
  },
  cardGrid: {
    display: 'grid',
    gridTemplateColumns: 'repeat(auto-fit, minmax(190px, 1fr))',
    gap: 16,
    marginBottom: 24,
  },
  card: {
    background: 'var(--admin-surface)',
    padding: 20,
    borderRadius: 12,
    border: '1px solid var(--admin-border)',
  },
  panel: {
    background: 'var(--admin-surface)',
    padding: 20,
    borderRadius: 12,
    border: '1px solid var(--admin-border)',
    marginBottom: 24,
    overflow: 'hidden',
  },
  table: {
    width: '100%',
    borderCollapse: 'collapse',
    textAlign: 'left',
    minWidth: 650,
  },
  th: {
    padding: 12,
    background: 'var(--admin-table-head)',
    borderBottom: '1px solid var(--admin-row-border)',
    whiteSpace: 'nowrap',
  },
  td: {
    padding: 12,
    borderBottom: '1px solid var(--admin-row-border)',
    fontSize: 14,
  },
  error: {
    background: 'var(--tk-danger-bg)',
    color: 'var(--tk-danger-text)',
    padding: 12,
    borderRadius: 8,
    marginBottom: 20,
  },
}