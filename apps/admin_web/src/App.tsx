import { lazy, Suspense, useEffect, useState } from 'react'
import { FileText, Users, LogOut, ShieldCheck, RefreshCw, ClipboardList, TrendingUp, Bell, Moon, Sun, Home, GraduationCap, BookOpen, Eye, EyeOff, History, Flag } from 'lucide-react'
import { isSupabaseConfigured, supabase } from './lib/supabase'
// Test Management Page — इसमें Subjects, Question Bank और Review के Tools भी उपलब्ध हैं।
const TestsPage = lazy(() => import('./pages/TestsPage'))
// Subjects और Topics का स्वतंत्र Management Page
const SubjectsTopicsPage = lazy(() => import('./pages/SubjectsTopicsPage'))
// Students Management Page
const StudentsPage = lazy(() => import('./pages/StudentsPage'))
// Student Performance Analytics Page
const AnalyticsPage = lazy(() => import('./pages/AnalyticsPage'))
// Notifications Management Page
const NotificationsPage = lazy(() => import('./pages/NotificationsPage'))
// Question Review History Audit Page
const QuestionReviewHistoryPage = lazy(() => import('./pages/QuestionReviewHistoryPage'))
const ReportedQuestionsPage = lazy(() => import('./pages/ReportedQuestionsPage'))
// Global Question Review Queue
const QuestionBankAdvanced = lazy(() => import('./pages/QuestionBankAdvanced'))

// Admin Dashboard के सभी मुख्य Statistics
type Stats = {
  students: number
  subjects: number
  tests: number
  questions: number
  attempts: number
  pendingReviews: number
}

// हालिया Student Activity का Data Structure
type Activity = {
  id: string
  studentName: string
  testTitle: string
  obtainedMarks: number
  totalMarks: number
  submittedAt: string
}

// Sidebar के लिए साफ Book + Graduation Cap वाला compact logo।
function TestKoshMark({ size = 30 }: { size?: number }) {
  return (
    <span
      role="img"
      aria-label="TestKosh"
      style={{
        display: 'inline-flex',
        width: size,
        height: size,
        flex: '0 0 auto',
        alignItems: 'center',
        justifyContent: 'center',
        position: 'relative',
        borderRadius: Math.max(9, size * 0.27),
        background: '#0F766E',
        color: '#FFFFFF',
        boxShadow: '0 2px 7px rgba(15, 118, 110, 0.22)',
      }}
    >
      <BookOpen
        size={size * 0.68}
        strokeWidth={2.2}
        style={{ position: 'absolute', bottom: size * 0.12, left: size * 0.16 }}
      />
      <GraduationCap
        size={size * 0.72}
        strokeWidth={2.4}
        color="#F97316"
        style={{ position: 'absolute', top: size * 0.01, left: size * 0.14 }}
      />
    </span>
  )
}

export default function App() {
  const validPages = ['dashboard', 'subjects', 'tests', 'students', 'analytics', 'notifications', 'review-queue', 'review-history', 'reports']
  const [selectedPage, setSelectedPage] = useState(() => {
    const hash = window.location.hash.replace(/^#\/?/, '')
    return validPages.includes(hash) ? hash : 'dashboard'
  })

  useEffect(() => {
    const handleHashChange = () => {
      const hash = window.location.hash.replace(/^#\/?/, '')
      setSelectedPage(validPages.includes(hash) ? hash : 'dashboard')
    }
    window.addEventListener('hashchange', handleHashChange)
    return () => window.removeEventListener('hashchange', handleHashChange)
  }, [])

  useEffect(() => {
    const nextHash = selectedPage === 'dashboard' ? '' : `#/${selectedPage}`
    if (window.location.hash !== nextHash) {
      window.history.replaceState(null, '', nextHash || window.location.pathname + window.location.search)
    }
  }, [selectedPage])
  // Admin के लिए Light और Dark Theme की Preference सुरक्षित रखें
  const [adminTheme, setAdminTheme] = useState<'light' | 'dark'>(() => {
    const savedTheme = localStorage.getItem('testkosh-admin-theme')
    return savedTheme === 'dark' ? 'dark' : 'light'
  })

  useEffect(() => {
    // चुनी हुई Theme पूरे Admin Workspace पर लागू करें
    document.documentElement.setAttribute('data-admin-theme', adminTheme)
    localStorage.setItem('testkosh-admin-theme', adminTheme)
  }, [adminTheme])

  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)
  const [loading, setLoading] = useState(true)
  const [isSubmitting, setIsSubmitting] = useState(false)
  const [admin, setAdmin] = useState(false)
  const [sessionEmail, setSessionEmail] = useState('')
  const [message, setMessage] = useState('')
  const [authError, setAuthError] = useState('')
  // Recent Student Activity की States
  const [recentActivities, setRecentActivities] = useState<Activity[]>([])
  const [activityLoading, setActivityLoading] = useState(false)
  const [activityError, setActivityError] = useState('')
  // Dashboard Refresh के दौरान Loading स्थिति
  const [isRefreshing, setIsRefreshing] = useState(false)
  // Dashboard खुलने से पहले सभी Counts की Default Value
  const [stats, setStats] = useState<Stats>({
    
    students: 0,
    subjects: 0,
    tests: 0,
    questions: 0,
    attempts: 0,
    pendingReviews: 0,
  })

  // Dashboard success/error message को कुछ सेकंड बाद अपने-आप हटाएँ।
  // इससे Refresh का message स्क्रीन पर स्थायी रूप से नहीं रहेगा।
  useEffect(() => {
    if (!message) return

    const messageTimer = window.setTimeout(() => {
      setMessage('')
    }, 4500)

    return () => window.clearTimeout(messageTimer)
  }, [message])

  // Check करें कि Login User authorized Admin है या नहीं
  async function checkAdmin(userId: string, userEmail = ''): Promise<'allowed' | 'unauthorized' | 'error'> {
    // केवल Active Admin को Dashboard Access दें
    const { data, error } = await supabase
      .from('admin_users')
      .select('id, role')
      .eq('user_id', userId)
      .eq('is_active', true)
      .eq('role', 'admin')
      .maybeSingle()

    if (error) {
      console.error('Admin verification query failed:', error.message)
      setAdmin(false)
      setAuthError('Admin access verify नहीं हो सका। Network connection जाँचें और दोबारा कोशिश करें।')
      return 'error'
    }

    if (!data) {
      setAdmin(false)
      setAuthError('इस Account को Admin Access नहीं मिला है।')
      return 'unauthorized'
    }

    setAdmin(true)
    setSessionEmail(userEmail)
    setAuthError('')
    setMessage('')
    return 'allowed'
  }

  // Existing Session और Auth Events को एक जगह सुरक्षित तरीके से Handle करें
  useEffect(() => {
    let isMounted = true

    // Session समाप्त होने या दूसरे Tab से Logout होने पर Dashboard बंद करें
    const { data: listener } = supabase.auth.onAuthStateChange(
      (event, session) => {
        if (!isMounted) return

        if (event === 'SIGNED_OUT') {
          setAdmin(false)
          setSessionEmail('')
          setPassword('')
          setMessage('')
          setLoading(false)
          return
        }

        // Token Refresh के बाद Admin Access दोबारा Verify करें।
        // setTimeout Supabase Auth Callback के अंदर Auth Lock Deadlock से बचाता है।
        if (
          (event === 'TOKEN_REFRESHED' || event === 'USER_UPDATED') &&
          session?.user
        ) {
          window.setTimeout(async () => {
            if (!isMounted) return
            const status = await checkAdmin(
              session.user.id,
              session.user.email ?? '',
            )
            if (status === 'unauthorized') {
              await supabase.auth.signOut()
              if (isMounted) setAuthError('इस Account को Admin Access नहीं मिला है।')
            }
          }, 0)
        }
      },
    )

    async function init() {
      if (!isSupabaseConfigured) {
        if (isMounted) {
          setAdmin(false)
          setSessionEmail('')
          setAuthError(
            'Supabase Configuration Missing: apps/admin_web/.env.local में VITE_SUPABASE_URL और VITE_SUPABASE_ANON_KEY जोड़ें।',
          )
          setLoading(false)
        }
        return
      }

      try {
        const { data, error } = await supabase.auth.getSession()
        if (error) throw error

        if (data.session?.user) {
          const status = await checkAdmin(
            data.session.user.id,
            data.session.user.email ?? '',
          )

          // पहले से मौजूद लेकिन Unauthorized Session को खुला न छोड़ें
          if (status === 'unauthorized') {
            await supabase.auth.signOut()
            if (isMounted) setAuthError('इस Account को Admin Access नहीं मिला है।')
          }
        } else {
          setAdmin(false)
          setSessionEmail('')
        }
      } catch (authError) {
        console.error('Admin Session Check Error:', authError)
        setAdmin(false)
        setSessionEmail('')
        setMessage('Login Session Verify नहीं हो सकी। कृपया दोबारा Login करें।')
      } finally {
        if (isMounted) setLoading(false)
      }
    }

    void init()

    return () => {
      isMounted = false
      listener.subscription.unsubscribe()
    }
  }, [])

  // Email और Password से Admin Login
  async function handleLogin(e: React.FormEvent) {
    e.preventDefault()
    if (!isSupabaseConfigured) {
      setAuthError(
        'Supabase Configuration Missing: apps/admin_web/.env.local में VITE_SUPABASE_URL और VITE_SUPABASE_ANON_KEY जोड़ें।',
      )
      return
    }
    setIsSubmitting(true)
    setAuthError('')

    const { data, error } = await supabase.auth.signInWithPassword({
      email,
      password,
    })

    if (error || !data.user) {
      setAuthError(error?.message ?? 'Login नहीं हो पाया।')
      setIsSubmitting(false)
      return
    }

    const status = await checkAdmin(data.user.id, data.user.email ?? '')

    // केवल Unauthorized User को Session से बाहर करें
    if (status === 'unauthorized') {
      await supabase.auth.signOut()
      setAuthError('इस Account को Admin Access नहीं मिला है।')
    }

    setIsSubmitting(false)
  }

  // Supabase से Platform के वास्तविक Statistics प्राप्त करें
  async function loadStats(showSuccessMessage = false) {
    setIsRefreshing(true)
    setMessage('')

    try {
      const results = await Promise.all([
        // Total Students
        supabase
          .from('profiles')
          .select('*', { count: 'exact', head: true }),

        // Total Subjects
        supabase
          .from('subjects')
          .select('*', { count: 'exact', head: true }),

        // Total Tests
        supabase
          .from('tests')
          .select('*', { count: 'exact', head: true }),

        // Total Questions
        supabase
          .from('questions')
          .select('*', { count: 'exact', head: true }),

        // Total Test Attempts
        supabase
          .from('test_attempts')
          .select('*', { count: 'exact', head: true }),

        // केवल Pending Question Reviews
        supabase
          .from('question_quality_reviews')
          .select('*', { count: 'exact', head: true })
          .eq('review_status', 'pending'),
      ])

      // किसी Query में Error आने पर गलत Counts अपडेट न करें
      const failedResult = results.find((result) => result.error)

      if (failedResult?.error) {
        console.error('Dashboard Statistics Error:', failedResult.error)
        setMessage('Statistics Load नहीं हुए। Supabase permissions जाँचें।')
        return
      }

      // सभी Counts Dashboard में अपडेट करें
      setStats({
        students: results[0].count ?? 0,
        subjects: results[1].count ?? 0,
        tests: results[2].count ?? 0,
        questions: results[3].count ?? 0,
        attempts: results[4].count ?? 0,
        pendingReviews: results[5].count ?? 0,
      })

      // Initial Dashboard Load पर अनावश्यक Success Toast न दिखाएँ।
      if (showSuccessMessage) {
        setMessage('Dashboard refreshed successfully.')
      }
    } catch (error) {
      console.error('Dashboard Load Error:', error)
      setMessage('Dashboard Statistics लोड नहीं हो सके।')
    } finally {
      // Success या Error दोनों स्थितियों में Loading बंद करें
      setIsRefreshing(false)
    }
  }

  // हाल ही में Test Submit करने वाले Students की जानकारी प्राप्त करें
  async function loadRecentActivity() {
    setActivityLoading(true)
    setActivityError('')

    try {
      // हालिया 8 Submitted Attempts प्राप्त करें
      const { data: attempts, error: attemptsError } = await supabase
        .from('test_attempts')
        .select('id, user_id, test_id, submitted_at, obtained_marks, total_marks')
        .eq('status', 'submitted')
        .not('submitted_at', 'is', null)
        .order('submitted_at', { ascending: false })
        .limit(8)

      if (attemptsError) throw attemptsError

      if (!attempts || attempts.length === 0) {
        setRecentActivities([])
        return
      }

      // Student और Test IDs की Unique Lists बनाएँ (Deleted Users के null ID हटाएँ)
      const studentIds = [...new Set(attempts.map((item) => item.user_id).filter((id): id is string => Boolean(id)))]
      const testIds = [...new Set(attempts.map((item) => item.test_id).filter((id): id is string => Boolean(id)))]

      // Student Profiles और Test Titles प्राप्त करें
      const [profilesResult, testsResult] = await Promise.all([
        studentIds.length > 0
          ? supabase.from('profiles').select('id, full_name').in('id', studentIds)
          : Promise.resolve({ data: [], error: null }),

        testIds.length > 0
          ? supabase.from('tests').select('id, title').in('id', testIds)
          : Promise.resolve({ data: [], error: null }),
      ])

      if (profilesResult.error) throw profilesResult.error
      if (testsResult.error) throw testsResult.error

      // IDs के आधार पर Student और Test की जानकारी जोड़ें
      const activities: Activity[] = attempts.map((attempt) => {
        const student = profilesResult.data?.find(
          (profile) => profile.id === attempt.user_id,
        )

        const test = testsResult.data?.find(
          (item) => item.id === attempt.test_id,
        )

        return {
          id: attempt.id,
          studentName: student?.full_name || 'Unknown Student',
          testTitle: test?.title || 'Unknown Test',
          obtainedMarks: Number(attempt.obtained_marks ?? 0),
          totalMarks: Number(attempt.total_marks ?? 0),
          submittedAt: attempt.submitted_at,
        }
      })

      setRecentActivities(activities)
    } catch (error) {
      console.error('Recent Activity Error:', error)
      setActivityError('Student Activity लोड नहीं हो सकी।')
    } finally {
      setActivityLoading(false)
    }
  }

  // Admin Dashboard खुलने पर Statistics और Recent Activity Load करें
  useEffect(() => {
    if (!admin) return
    let active = true
    Promise.resolve().then(() => {
      if (!active) return
      void loadStats()
      void loadRecentActivity()
    })
    return () => { active = false }
  }, [admin])

  async function handleLogout() {
    await supabase.auth.signOut()
    setAdmin(false)
    setSessionEmail('')
    setPassword('')
    setMessage('')
  }

  if (loading) {
    return <div className="loading-screen">TestKosh Admin Loading...</div>
  }

  // Admin Login Screen
  if (!admin) {
    return (
      <main className="login-page">
        <form className="login-card" onSubmit={handleLogin}>
          <div className="login-brand-logo">
            <img
              src="/testkosh_admin_logo.png"
              alt="TestKosh — Prepare Smart. Achieve More."
            />
          </div>
          <h1>Admin Login</h1>
          <p>TestKosh Admin Panel में सुरक्षित Login करें</p>

          <label>Email Address</label>
          <input
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder="admin@example.com"
            required
          />

          <label>Password</label>
          <div style={{ position: 'relative', display: 'flex', alignItems: 'center' }}>
            <input
              type={showPassword ? 'text' : 'password'}
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="Enter password"
              style={{ width: '100%', paddingRight: 42 }}
              required
            />
            <button
              type="button"
              onClick={() => setShowPassword((prev) => !prev)}
              aria-label={showPassword ? 'Hide password' : 'Show password'}
              title={showPassword ? 'Hide password' : 'Show password'}
              style={{
                position: 'absolute',
                right: 10,
                background: 'transparent',
                border: 0,
                color: 'var(--admin-muted)',
                cursor: 'pointer',
                display: 'inline-flex',
                padding: 4,
              }}
            >
              {showPassword ? <EyeOff size={18} /> : <Eye size={18} />}
            </button>
          </div>

          {(authError || message) && <div className="error-message">{authError || message}</div>}

          <button className="primary-button" disabled={isSubmitting}>
            {isSubmitting ? 'Logging in...' : 'Login to Dashboard'}
          </button>
        </form>
      </main>
    )
  }

  // Dashboard के Statistics और उनके सीधे Navigation Targets
  const cards = [
    { title: 'Total Students', value: stats.students, detail: 'Registered learners', icon: Users, page: 'students' },
    { title: 'Total Subjects', value: stats.subjects, detail: 'Independent subjects', icon: FileText, page: 'subjects' },
    { title: 'Total Tests', value: stats.tests, detail: 'Created test papers', icon: ClipboardList, page: 'tests' },
    { title: 'Total Questions', value: stats.questions, detail: 'Question bank', icon: FileText, page: 'review-queue' },
    { title: 'Total Attempts', value: stats.attempts, detail: 'Submitted attempts', icon: TrendingUp, page: 'analytics' },
    { title: 'Pending Reviews', value: stats.pendingReviews, detail: 'Questions awaiting verification', icon: ShieldCheck, page: 'review-queue', review: true },
  ]

  return (
    <div className="admin-layout" data-admin-theme={adminTheme}>

<aside className="sidebar">
  {/* TestKosh Logo पर क्लिक करने से Dashboard Home खुलेगा */}
  <div
    className="sidebar-brand"
    role="button"
    tabIndex={0}
    title="Go to Dashboard Home"
    onClick={() => setSelectedPage('dashboard')}
    onKeyDown={(e) => {
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault()
        setSelectedPage('dashboard')
      }
    }}
  >
    <span className="sidebar-brand-icon"><TestKoshMark size={34} /></span>
    <span className="sidebar-brand-copy">
      <strong>Test<span>Kosh</span></strong>
      <small>ADMIN CONSOLE</small>
    </span>
  </div>

  <div className="sidebar-label">WORKSPACE</div>

  {/* Dashboard को हमेशा स्पष्ट Navigation Tab के रूप में रखें */}
  <button
    className={`menu-item ${selectedPage === 'dashboard' ? 'active' : ''}`}
    title="Dashboard"
    aria-label="Dashboard"
    onClick={() => setSelectedPage('dashboard')}
  >
    <Home size={19} />
    <span>Dashboard</span>
  </button>

  {/* Subjects & Topics को Test Builder से अलग सीधा Navigation दें */}
  <button
    className={`menu-item ${selectedPage === 'subjects' ? 'active' : ''}`}
    title="Subjects & Topics"
    aria-label="Subjects & Topics"
    onClick={() => setSelectedPage('subjects')}
  >
    <BookOpen size={19} />
    <span>Subjects & Topics</span>
  </button>

  <button
    className={`menu-item ${selectedPage === 'tests' ? 'active' : ''}`}
    title="Test Builder"
    aria-label="Test Builder"
    onClick={() => setSelectedPage('tests')}
  >
    <ClipboardList size={19} />
    <span>Test Builder</span>
  </button>

  <div className="sidebar-label">STUDENT & PLATFORM</div>

  <button
    className={`menu-item ${selectedPage === 'students' ? 'active' : ''}`}
    title="Students"
    aria-label="Students"
    onClick={() => setSelectedPage('students')}
  >
    <Users size={19} />
    <span>Students</span>
  </button>

  <button
    className={`menu-item ${selectedPage === 'analytics' ? 'active' : ''}`}
    title="Analytics & Reports"
    aria-label="Analytics & Reports"
    onClick={() => setSelectedPage('analytics')}
  >
    <TrendingUp size={19} />
    <span>Analytics & Reports</span>
  </button>

  <button
    className={`menu-item ${selectedPage === 'notifications' ? 'active' : ''}`}
    title="Notifications"
    aria-label="Notifications"
    onClick={() => setSelectedPage('notifications')}
  >
    <Bell size={19} />
    <span>Notifications</span>
  </button>

  <button
    className={`menu-item ${selectedPage === 'review-history' ? 'active' : ''}`}
    title="Review History"
    aria-label="Review History"
    onClick={() => setSelectedPage('review-history')}
  >
    <History size={19} />
    <span>Review History</span>
  </button>

  <button
    className={`menu-item ${selectedPage === 'reports' ? 'active' : ''}`}
    title="Reported Questions"
    aria-label="Reported Questions"
    onClick={() => setSelectedPage('reports')}
  >
    <Flag size={19} />
    <span>Reported Questions</span>
  </button>

  {/* Logout */}
  <button className="logout-button" onClick={handleLogout}>
    <LogOut size={18} />
    <span>Logout</span>
  </button>
</aside>

      <main className="dashboard-main">
        <header className="topbar">
          <div>
            <h2>
              {selectedPage === 'subjects'
                  ? 'Subjects & Topics'
              : selectedPage === 'tests'
                  ? 'Test Builder'
              : selectedPage === 'students'
                  ? 'Students Management'
              : selectedPage === 'analytics'
                  ? 'Analytics & Reports'
              : selectedPage === 'notifications'
                  ? 'Notifications Management'
              : selectedPage === 'review-queue'
                  ? 'Question Review Queue'
              : selectedPage === 'review-history'
                  ? 'Question Review History'
              : selectedPage === 'reports'
                  ? 'Reported Questions'
              : 'Dashboard'}
            </h2>  
          <p title="TestKosh Admin Panel">Admin Panel</p>
          </div>
          <div className="topbar-actions">
            <button
              className="admin-theme-toggle"
              type="button"
              onClick={() => setAdminTheme((current) => current === 'light' ? 'dark' : 'light')}
              aria-label={adminTheme === 'light' ? 'Switch to dark theme' : 'Switch to light theme'}
              title={adminTheme === 'light' ? 'Dark Mode चालू करें' : 'Light Mode चालू करें'}
            >
              <span className="admin-theme-toggle-icon">
                {adminTheme === 'light' ? <Moon size={17} /> : <Sun size={17} />}
              </span>
              <span className="admin-theme-toggle-copy">
                <strong>{adminTheme === 'light' ? 'Dark' : 'Light'}</strong>
                <small>MODE</small>
              </span>
            </button>
            <div className="admin-email">
              <ShieldCheck size={18} />
              {sessionEmail}
            </div>
          </div>
        </header>


    <Suspense fallback={<div className="loading-screen">Section लोड हो रहा है...</div>}>
    {selectedPage === 'subjects' ? (
      <SubjectsTopicsPage />
    ) : selectedPage === 'tests' ? (
      <TestsPage />
    ) : selectedPage === 'students' ? (
      <StudentsPage />
    ) : selectedPage === 'analytics' ? (
      <AnalyticsPage />
    ) : selectedPage === 'notifications' ? (
      <NotificationsPage />
    ) : selectedPage === 'review-queue' ? (
      <QuestionBankAdvanced
        reviewMode={true}
        onComplete={() => void loadStats()}
      />
    ) : selectedPage === 'reports' ? (
      <ReportedQuestionsPage />
    ) : selectedPage === 'review-history' ? (
      <QuestionReviewHistoryPage />
    ) : (
  <>
    {/* STEP 18: Professional Dashboard Overview */}
    <section className="dashboard-hero">
      <div className="dashboard-hero-copy">
        <span className="dashboard-eyebrow">TESTKOSH ADMIN CONSOLE</span>
        <h1>Welcome back, Admin</h1>
        <p>अपने Subject-Based Rajasthan Preparation Platform की पूरी स्थिति एक जगह देखें।</p>
        <div className="dashboard-hero-meta">
          <span><span className="dashboard-live-dot" /> Admin workspace active</span>
          <span>Free Learning Platform</span>
        </div>
      </div>
      <button
        className="dashboard-refresh-button"
        type="button"
        onClick={() => {
          loadStats(true)
          loadRecentActivity()
        }}
        disabled={isRefreshing || activityLoading}
        title="Refresh Dashboard Data"
      >
        <RefreshCw
          size={17}
          className={isRefreshing || activityLoading ? 'refresh-icon-spinning' : ''}
        />
        {isRefreshing || activityLoading ? 'Refreshing...' : 'Refresh Dashboard'}
      </button>
      <div className="dashboard-hero-mark" aria-hidden="true">
        <ShieldCheck size={74} />
      </div>
    </section>

    {message && (
      <div className="dashboard-status-message" role="status">
        {message}
      </div>
    )}

    <section className="dashboard-section-heading">
      <div>
        <span>PLATFORM SNAPSHOT</span>
        <h2>Overview Statistics</h2>
        <p>किसी भी Card पर क्लिक करके संबंधित Management Section खोलें।</p>
      </div>
      <span className="dashboard-data-label">
        {isRefreshing ? 'Updating data...' : 'Live database counts'}
      </span>
    </section>

    <section className="stats-grid dashboard-stats-grid">
      {cards.map((card) => {
        const Icon = card.icon
        return (
          <button
            type="button"
            className={`stat-card stat-card-action dashboard-stat-card ${card.review && card.value > 0 ? 'dashboard-stat-attention' : ''}`}
            key={card.title}
            title={card.review ? 'Pending Questions की Review करें' : `${card.title} खोलें`}
            onClick={() => setSelectedPage(card.page)}
          >
            <div className="dashboard-stat-top">
              <div className="stat-icon"><Icon size={22} /></div>
              <span className="dashboard-card-arrow">↗</span>
            </div>
            <p>{card.title}</p>
            <h2>{card.value.toLocaleString('en-IN')}</h2>
            <div className="dashboard-stat-bottom">
              <small>{card.detail}</small>
              <small className="dashboard-open-label">Open</small>
            </div>
          </button>
        )
      })}
    </section>

    <section className="dashboard-lower-grid">
      <div className="dashboard-panel dashboard-actions-panel">
        <div className="dashboard-panel-heading">
          <div>
            <span>WORKSPACE</span>
            <h3>Quick Actions</h3>
            <p>रोज़मर्रा के Admin काम सीधे शुरू करें।</p>
          </div>
        </div>
        <div className="dashboard-quick-actions">
          <button type="button" onClick={() => setSelectedPage('tests')}>
            <ClipboardList size={18} /> <span><strong>Manage Tests</strong><small>Test बनाएं और Publish करें</small></span>
          </button>
          <button type="button" onClick={() => setSelectedPage('subjects')}>
            <BookOpen size={18} /> <span><strong>Subjects & Topics</strong><small>विषय और टॉपिक व्यवस्थित करें</small></span>
          </button>
          <button type="button" onClick={() => setSelectedPage('students')}>
            <Users size={18} /> <span><strong>Students</strong><small>विद्यार्थी रिपोर्ट और अकाउंट देखें</small></span>
          </button>
          <button type="button" onClick={() => setSelectedPage('analytics')}>
            <TrendingUp size={18} /> <span><strong>Analytics & CSV</strong><small>स्कोर और लीडरबोर्ड एक्सपोर्ट करें</small></span>
          </button>
          <button type="button" onClick={() => setSelectedPage('notifications')}>
            <Bell size={18} /> <span><strong>Notifications</strong><small>Student announcements भेजें</small></span>
          </button>
          <button type="button" onClick={() => setSelectedPage('review-history')}>
            <History size={18} /> <span><strong>Review History</strong><small>Question verification ऑडिट देखें</small></span>
          </button>
        </div>
      </div>

      <div className="dashboard-panel dashboard-review-panel">
        <div className="dashboard-panel-heading">
          <div>
            <span>QUALITY CONTROL</span>
            <h3>Question Review Queue</h3>
            <p>Verified content ही Students तक पहुँचाएँ।</p>
          </div>
          <div className="dashboard-review-icon"><ShieldCheck size={22} /></div>
        </div>
        <div className="dashboard-review-count">
          <strong>{stats.pendingReviews.toLocaleString('en-IN')}</strong>
          <span>Pending Reviews</span>
        </div>
        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
          <button
            type="button"
            className="dashboard-review-button"
            onClick={() => setSelectedPage('review-queue')}
          >
            Review Questions <span aria-hidden="true">→</span>
          </button>
          <button
            type="button"
            className="dashboard-review-button"
            onClick={() => setSelectedPage('review-history')}
            style={{ background: 'var(--admin-surface-soft)', color: 'var(--admin-heading)', border: '1px solid var(--admin-border)' }}
          >
            Audit History
          </button>
        </div>
      </div>
    </section>

    <section className="activity-panel dashboard-activity-panel">
      <div className="activity-header">
        <div>
          <span className="dashboard-activity-eyebrow">STUDENT ENGAGEMENT</span>
          <h3>Recent Student Activity</h3>
          <p>हाल ही में Submit किए गए Tests की गतिविधि।</p>
        </div>
        <button
          className="refresh-button"
          type="button"
          onClick={loadRecentActivity}
          disabled={activityLoading}
        >
          <RefreshCw
            size={16}
            className={activityLoading ? 'refresh-icon-spinning' : ''}
          />
          {activityLoading ? 'Loading...' : 'Refresh Activity'}
        </button>
      </div>

      {activityLoading ? (
        <p className="activity-message">Student activity लोड हो रही है...</p>
      ) : activityError ? (
        <p className="activity-error">{activityError}</p>
      ) : recentActivities.length === 0 ? (
        <div className="dashboard-empty-activity">
          <TrendingUp size={25} />
          <strong>अभी कोई Submitted Test Activity नहीं है।</strong>
          <span>Student के Test Submit करने के बाद हालिया गतिविधि यहाँ दिखाई देगी।</span>
        </div>
      ) : (
        <div className="activity-table-wrapper">
          <table className="activity-table">
            <thead>
              <tr>
                <th>Student</th>
                <th>Test Name</th>
                <th>Marks</th>
                <th>Submitted At</th>
              </tr>
            </thead>
            <tbody>
              {recentActivities.map((activity) => (
                <tr key={activity.id}>
                  <td>{activity.studentName}</td>
                  <td>{activity.testTitle}</td>
                  <td><strong>{activity.obtainedMarks} / {activity.totalMarks}</strong></td>
                  <td>
                    {new Date(activity.submittedAt).toLocaleString('en-IN', {
                      dateStyle: 'medium',
                      timeStyle: 'short',
                    })}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </section>
  </>

    )}
    </Suspense>
      </main>
  </div>
  )
}