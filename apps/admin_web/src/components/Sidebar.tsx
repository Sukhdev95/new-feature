import {
  Bell,
  BookOpen,
  ClipboardList,
  Flag,
  LifeBuoy,
  Home,
  LogOut,
  TrendingUp,
  Users,
  X,
} from 'lucide-react'
import { TestKoshMark } from './TestKoshMark'
import type { AdminPage } from './adminTypes'

type SidebarProps = {
  selectedPage: AdminPage
  onSelectPage: (page: AdminPage) => void
  onLogout: () => void
  isOpen?: boolean
  onClose?: () => void
  pendingReviews?: number
  openReports?: number
  openTickets?: number
}

export function Sidebar({
  selectedPage,
  onSelectPage,
  onLogout,
  isOpen = false,
  onClose,
  pendingReviews = 0,
  openReports = 0,
  openTickets = 0,
}: SidebarProps) {
  const handleSelect = (page: AdminPage) => {
    onSelectPage(page)
    onClose?.()
  }

  return (
    <aside className={`sidebar ${isOpen ? 'sidebar-mobile-open' : ''}`}>
      <button
        type="button"
        className="sidebar-mobile-close"
        onClick={onClose}
        aria-label="Close navigation menu"
      >
        <X size={20} />
      </button>
      {/* TestKosh Logo पर क्लिक करने से Dashboard Home खुलेगा */}
      <div
        className="sidebar-brand"
        role="button"
        tabIndex={0}
        title="Go to Dashboard Home"
        onClick={() => handleSelect('dashboard')}
        onKeyDown={(e) => {
          if (e.key === 'Enter' || e.key === ' ') {
            e.preventDefault()
            onSelectPage('dashboard')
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

      <button
        className={`menu-item ${selectedPage === 'dashboard' ? 'active' : ''}`}
        title="Dashboard"
        aria-label="Dashboard"
        onClick={() => handleSelect('dashboard')}
      >
        <Home size={19} />
        <span>Dashboard</span>
        {pendingReviews > 0 && (
          <span className="sidebar-badge sidebar-badge-amber" title={`${pendingReviews} pending review`}>
            {pendingReviews > 99 ? '99+' : pendingReviews}
          </span>
        )}
      </button>

      <button
        className={`menu-item ${selectedPage === 'subjects' ? 'active' : ''}`}
        title="Subjects & Topics"
        aria-label="Subjects & Topics"
        onClick={() => handleSelect('subjects')}
      >
        <BookOpen size={19} />
        <span>Subjects & Topics</span>
      </button>

      <button
        className={`menu-item ${selectedPage === 'tests' ? 'active' : ''}`}
        title="Test Builder"
        aria-label="Test Builder"
        onClick={() => handleSelect('tests')}
      >
        <ClipboardList size={19} />
        <span>Test Builder</span>
      </button>

      <div className="sidebar-label">STUDENT & PLATFORM</div>

      <button
        className={`menu-item ${selectedPage === 'students' ? 'active' : ''}`}
        title="Students"
        aria-label="Students"
        onClick={() => handleSelect('students')}
      >
        <Users size={19} />
        <span>Students</span>
      </button>

      <button
        className={`menu-item ${selectedPage === 'analytics' ? 'active' : ''}`}
        title="Analytics & Reports"
        aria-label="Analytics & Reports"
        onClick={() => handleSelect('analytics')}
      >
        <TrendingUp size={19} />
        <span>Analytics & Reports</span>
      </button>

      <button
        className={`menu-item ${selectedPage === 'notifications' ? 'active' : ''}`}
        title="Notifications"
        aria-label="Notifications"
        onClick={() => handleSelect('notifications')}
      >
        <Bell size={19} />
        <span>Notifications</span>
      </button>

      <button
        className={`menu-item ${selectedPage === 'reports' ? 'active' : ''}`}
        title="Reported Questions"
        aria-label="Reported Questions"
        onClick={() => handleSelect('reports')}
      >
        <Flag size={19} />
        <span>Reported Questions</span>
        {openReports > 0 && (
          <span className="sidebar-badge sidebar-badge-red" title={`${openReports} open reports`}>
            {openReports > 99 ? '99+' : openReports}
          </span>
        )}
      </button>

      <button
        className={`menu-item ${selectedPage === 'support-tickets' ? 'active' : ''}`}
        title="Support Tickets"
        aria-label="Support Tickets"
        onClick={() => handleSelect('support-tickets')}
      >
        <LifeBuoy size={19} />
        <span>Support Tickets</span>
        {openTickets > 0 && (
          <span className="sidebar-badge sidebar-badge-red" title={`${openTickets} open tickets`}>
            {openTickets > 99 ? '99+' : openTickets}
          </span>
        )}
      </button>

      <button className="logout-button" onClick={onLogout}>
        <LogOut size={18} />
        <span>Logout</span>
      </button>
    </aside>
  )
}
