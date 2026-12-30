import {
  Bell,
  BookOpen,
  ClipboardList,
  FileText,
  History,
  RefreshCw,
  ShieldCheck,
  TrendingUp,
  Users,
} from 'lucide-react'
import type { Activity, AdminPage, Stats } from './adminTypes'

type DashboardHomeProps = {
  stats: Stats
  message: string
  isRefreshing: boolean
  recentActivities: Activity[]
  activityLoading: boolean
  activityError: string
  onRefreshDashboard: () => void
  onRefreshActivity: () => void
  onSelectPage: (page: AdminPage) => void
}

export function DashboardHome({
  stats,
  message,
  isRefreshing,
  recentActivities,
  activityLoading,
  activityError,
  onRefreshDashboard,
  onRefreshActivity,
  onSelectPage,
}: DashboardHomeProps) {
  const cards: Array<{
    title: string
    value: number
    detail: string
    icon: typeof Users
    page: AdminPage
    review?: boolean
  }> = [
    { title: 'Total Students', value: stats.students, detail: 'Registered learners', icon: Users, page: 'students' },
    { title: 'Total Subjects', value: stats.subjects, detail: 'Independent subjects', icon: FileText, page: 'subjects' },
    { title: 'Total Tests', value: stats.tests, detail: 'Created test papers', icon: ClipboardList, page: 'tests' },
    { title: 'Total Questions', value: stats.questions, detail: 'Question bank', icon: FileText, page: 'review-queue' },
    { title: 'Total Attempts', value: stats.attempts, detail: 'Submitted attempts', icon: TrendingUp, page: 'analytics' },
    { title: 'Pending Reviews', value: stats.pendingReviews, detail: 'Questions awaiting verification', icon: ShieldCheck, page: 'review-queue', review: true },
  ]

  return (
    <>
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
          onClick={onRefreshDashboard}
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
              onClick={() => onSelectPage(card.page)}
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
            <button type="button" onClick={() => onSelectPage('tests')}>
              <ClipboardList size={18} /> <span><strong>Manage Tests</strong><small>Test बनाएं और Publish करें</small></span>
            </button>
            <button type="button" onClick={() => onSelectPage('subjects')}>
              <BookOpen size={18} /> <span><strong>Subjects & Topics</strong><small>विषय और टॉपिक व्यवस्थित करें</small></span>
            </button>
            <button type="button" onClick={() => onSelectPage('students')}>
              <Users size={18} /> <span><strong>Students</strong><small>विद्यार्थी रिपोर्ट और अकाउंट देखें</small></span>
            </button>
            <button type="button" onClick={() => onSelectPage('analytics')}>
              <TrendingUp size={18} /> <span><strong>Analytics & CSV</strong><small>स्कोर और लीडरबोर्ड एक्सपोर्ट करें</small></span>
            </button>
            <button type="button" onClick={() => onSelectPage('notifications')}>
              <Bell size={18} /> <span><strong>Notifications</strong><small>Student announcements भेजें</small></span>
            </button>
            <button type="button" onClick={() => onSelectPage('review-history')}>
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
              onClick={() => onSelectPage('review-queue')}
            >
              Review Questions <span aria-hidden="true">→</span>
            </button>
            <button
              type="button"
              className="dashboard-review-button"
              onClick={() => onSelectPage('review-history')}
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
            onClick={onRefreshActivity}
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
  )
}
