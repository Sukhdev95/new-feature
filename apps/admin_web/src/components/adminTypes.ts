export const VALID_PAGES = [
  'dashboard',
  'subjects',
  'tests',
  'students',
  'analytics',
  'notifications',
  'review-queue',
  'review-history',
  'reports',
  'support-tickets',
] as const

export type AdminPage = (typeof VALID_PAGES)[number]

export const PAGE_TITLES: Record<AdminPage, string> = {
  dashboard: 'Dashboard',
  subjects: 'Subjects & Topics',
  tests: 'Test Builder',
  students: 'Students Management',
  analytics: 'Analytics & Reports',
  notifications: 'Notifications Management',
  'review-queue': 'Question Review Queue',
  'review-history': 'Question Review History',
  reports: 'Reported Questions',
  'support-tickets': 'Support Tickets',
}

// Admin Dashboard के सभी मुख्य Statistics
export type Stats = {
  students: number
  subjects: number
  tests: number
  questions: number
  attempts: number
  pendingReviews: number
}

// हालिया Student Activity का Data Structure
export type Activity = {
  id: string
  studentName: string
  testTitle: string
  obtainedMarks: number
  totalMarks: number
  submittedAt: string
}

export function parseAdminPageHash(hash: string): AdminPage {
  const cleaned = hash.replace(/^#\/?/, '')
  return (VALID_PAGES as readonly string[]).includes(cleaned)
    ? (cleaned as AdminPage)
    : 'dashboard'
}
