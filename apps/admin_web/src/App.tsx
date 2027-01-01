import { lazy, Suspense, useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { Menu, Moon, ShieldCheck, Sun } from 'lucide-react'
import { isSupabaseConfigured, supabase } from './lib/supabase'
import { DashboardHome } from './components/DashboardHome'
import { LoginScreen } from './components/LoginScreen'
import { Sidebar } from './components/Sidebar'
import {
  PAGE_TITLES,
  parseAdminPageHash,
  type Activity,
  type AdminPage,
  type Stats,
} from './components/adminTypes'

const TestsPage = lazy(() => import('./pages/TestsPage'))
const SubjectsTopicsPage = lazy(() => import('./pages/SubjectsTopicsPage'))
const StudentsPage = lazy(() => import('./pages/StudentsPage'))
const AnalyticsPage = lazy(() => import('./pages/AnalyticsPage'))
const NotificationsPage = lazy(() => import('./pages/NotificationsPage'))
const ReportedQuestionsPage = lazy(() => import('./pages/ReportedQuestionsPage'))
const SupportTicketsPage = lazy(() => import('./pages/SupportTicketsPage'))
const QuestionBankAdvanced = lazy(() => import('./pages/QuestionBankAdvanced'))

export default function App() {
  const [selectedPage, setSelectedPage] = useState<AdminPage>(() =>
    parseAdminPageHash(window.location.hash),
  )

  useEffect(() => {
    const handleHashChange = () => {
      setSelectedPage(parseAdminPageHash(window.location.hash))
    }
    window.addEventListener('hashchange', handleHashChange)
    return () => window.removeEventListener('hashchange', handleHashChange)
  }, [])

  useEffect(() => {
    const nextHash = selectedPage === 'dashboard' ? '' : `#/${selectedPage}`
    if (window.location.hash !== nextHash) {
      window.history.replaceState(
        null,
        '',
        nextHash || window.location.pathname + window.location.search,
      )
    }
  }, [selectedPage])

  const [adminTheme, setAdminTheme] = useState<'light' | 'dark'>(() => {
    const savedTheme = localStorage.getItem('testkosh-admin-theme')
    return savedTheme === 'dark' ? 'dark' : 'light'
  })

  useEffect(() => {
    document.documentElement.setAttribute('data-admin-theme', adminTheme)
    localStorage.setItem('testkosh-admin-theme', adminTheme)
  }, [adminTheme])

  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [showPassword, setShowPassword] = useState(false)
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false)
  const [loading, setLoading] = useState(true)
  const [isSubmitting, setIsSubmitting] = useState(false)
  const [admin, setAdmin] = useState(false)
  const [sessionEmail, setSessionEmail] = useState('')
  const [message, setMessage] = useState('')
  const [authError, setAuthError] = useState('')
  const [recentActivities, setRecentActivities] = useState<Activity[]>([])
  const [activityLoading, setActivityLoading] = useState(false)
  const [activityError, setActivityError] = useState('')
  const [isRefreshing, setIsRefreshing] = useState(false)
  const [sidebarBadges, setSidebarBadges] = useState({ openReports: 0, openTickets: 0 })
  const [stats, setStats] = useState<Stats>({
    students: 0,
    subjects: 0,
    tests: 0,
    questions: 0,
    attempts: 0,
    pendingReviews: 0,
  })

  useEffect(() => {
    if (!message) return
    const messageTimer = window.setTimeout(() => setMessage(''), 4500)
    return () => window.clearTimeout(messageTimer)
  }, [message])

  async function checkAdmin(
    userId: string,
    userEmail = '',
  ): Promise<'allowed' | 'unauthorized' | 'error'> {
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

  useEffect(() => {
    let isMounted = true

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
          if (status === 'unauthorized') {
            await supabase.auth.signOut()
            if (isMounted) setAuthError('इस Account को Admin Access नहीं मिला है।')
          }
        } else {
          setAdmin(false)
          setSessionEmail('')
        }
      } catch (err) {
        console.error('Admin Session Check Error:', err)
        setAdmin(false)
        setSessionEmail('')
        setAuthError('Login Session Verify नहीं हो सकी। कृपया दोबारा Login करें।')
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

  async function handleLogin(e: FormEvent) {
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
    if (status === 'unauthorized') {
      await supabase.auth.signOut()
      setAuthError('इस Account को Admin Access नहीं मिला है।')
    }

    setIsSubmitting(false)
  }

  async function loadStats(showSuccessMessage = false) {
    setIsRefreshing(true)
    setMessage('')

    try {
      const results = await Promise.all([
        supabase.from('profiles').select('*', { count: 'exact', head: true }),
        supabase.from('subjects').select('*', { count: 'exact', head: true }),
        supabase.from('tests').select('*', { count: 'exact', head: true }),
        supabase.from('questions').select('*', { count: 'exact', head: true }),
        supabase.from('test_attempts').select('*', { count: 'exact', head: true }),
        supabase
          .from('question_quality_reviews')
          .select('*', { count: 'exact', head: true })
          .eq('review_status', 'pending'),
        supabase
          .from('question_reports')
          .select('*', { count: 'exact', head: true })
          .eq('status', 'open'),
        supabase
          .from('support_feedback')
          .select('*', { count: 'exact', head: true })
          .eq('status', 'open'),
      ])

      const failedResult = results.slice(0, 6).find((result) => result.error)
      if (failedResult?.error) {
        console.error('Dashboard Statistics Error:', failedResult.error)
        setMessage('Statistics Load नहीं हुए। Supabase permissions जाँचें।')
        return
      }

      setStats({
        students: results[0].count ?? 0,
        subjects: results[1].count ?? 0,
        tests: results[2].count ?? 0,
        questions: results[3].count ?? 0,
        attempts: results[4].count ?? 0,
        pendingReviews: results[5].count ?? 0,
      })
      setSidebarBadges({
        openReports: results[6].error ? 0 : (results[6].count ?? 0),
        openTickets: results[7].error ? 0 : (results[7].count ?? 0),
      })

      if (showSuccessMessage) {
        setMessage('Dashboard refreshed successfully.')
      }
    } catch (error) {
      console.error('Dashboard Load Error:', error)
      setMessage('Dashboard Statistics लोड नहीं हो सके।')
    } finally {
      setIsRefreshing(false)
    }
  }

  async function loadRecentActivity() {
    setActivityLoading(true)
    setActivityError('')

    try {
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

      const studentIds = [...new Set(attempts.map((item) => item.user_id).filter((id): id is string => Boolean(id)))]
      const testIds = [...new Set(attempts.map((item) => item.test_id).filter((id): id is string => Boolean(id)))]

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

      const activities: Activity[] = attempts.map((attempt) => {
        const student = profilesResult.data?.find((profile) => profile.id === attempt.user_id)
        const test = testsResult.data?.find((item) => item.id === attempt.test_id)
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

  if (!admin) {
    return (
      <LoginScreen
        email={email}
        password={password}
        showPassword={showPassword}
        isSubmitting={isSubmitting}
        errorMessage={authError || message}
        onEmailChange={setEmail}
        onPasswordChange={setPassword}
        onToggleShowPassword={() => setShowPassword((prev) => !prev)}
        onSubmit={handleLogin}
      />
    )
  }

  return (
    <div className="admin-layout" data-admin-theme={adminTheme}>
      {mobileMenuOpen && (
        <div
          className="sidebar-backdrop"
          onClick={() => setMobileMenuOpen(false)}
          aria-hidden="true"
        />
      )}
      <Sidebar
        selectedPage={selectedPage}
        onSelectPage={setSelectedPage}
        onLogout={handleLogout}
        isOpen={mobileMenuOpen}
        onClose={() => setMobileMenuOpen(false)}
        pendingReviews={stats.pendingReviews}
        openReports={sidebarBadges.openReports}
        openTickets={sidebarBadges.openTickets}
      />

      <main className="dashboard-main">
        <header className="topbar">
          <div className="topbar-title-group">
            <button
              type="button"
              className="mobile-menu-button"
              onClick={() => setMobileMenuOpen(true)}
              aria-label="Open navigation menu"
            >
              <Menu size={22} />
            </button>
            <div>
              <h2>{PAGE_TITLES[selectedPage]}</h2>
              <p title="TestKosh Admin Panel">Admin Panel</p>
            </div>
          </div>
          <div className="topbar-actions">
            <button
              className="admin-theme-toggle"
              type="button"
              onClick={() => setAdminTheme((current) => (current === 'light' ? 'dark' : 'light'))}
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
            <ReportedQuestionsPage onUpdated={() => void loadStats()} />
          ) : selectedPage === 'support-tickets' ? (
            <SupportTicketsPage />
          ) : (
            <DashboardHome
              stats={stats}
              message={message}
              isRefreshing={isRefreshing}
              recentActivities={recentActivities}
              activityLoading={activityLoading}
              activityError={activityError}
              onRefreshDashboard={() => {
                void loadStats(true)
                void loadRecentActivity()
              }}
              onRefreshActivity={() => void loadRecentActivity()}
              onSelectPage={setSelectedPage}
            />
          )}
        </Suspense>
      </main>
    </div>
  )
}
