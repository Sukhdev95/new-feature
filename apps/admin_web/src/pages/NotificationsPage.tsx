import { useEffect, useState } from 'react'
import {
  Bell, Plus, Edit, Trash2, X, Save, RefreshCw,
  Eye, CalendarClock, AlertCircle, CheckCircle, Search
} from 'lucide-react'
import { supabase } from '../lib/supabase'

// Announcement का Type
type Announcement = {
  id: string
  title_hi: string
  title_en: string
  body_hi: string
  body_en: string
  priority: 'normal' | 'important' | 'urgent'
  audience_type: 'all'
  status: 'draft' | 'scheduled' | 'published' | 'archived'
  scheduled_at: string | null
  published_at: string | null
  expires_at: string | null
  created_at: string
}

type FormData = {
  title_hi: string
  title_en: string
  body_hi: string
  body_en: string
  priority: 'normal' | 'important' | 'urgent'
  audience_type: 'all'
  status: 'draft' | 'scheduled' | 'published'
  scheduled_at: string
  expires_at: string
}

// Date को HTML datetime-local Input के Format में बदलना
function toDateTimeLocal(value: string | null) {
  if (!value) return ''

  const date = new Date(value)
  const localDate = new Date(
    date.getTime() - date.getTimezoneOffset() * 60000
  )

  return localDate.toISOString().slice(0, 16)
}

// Initial Form Values
const emptyForm: FormData = {
  title_hi: '',
  title_en: '',
  body_hi: '',
  body_en: '',
  priority: 'normal',
  audience_type: 'all',
  status: 'draft',
  scheduled_at: '',
  expires_at: '',
}

export default function NotificationsPage() {
  const [announcements, setAnnouncements] = useState<Announcement[]>([])
  const [readCounts, setReadCounts] = useState<Record<string, number>>({})

  const [form, setForm] = useState<FormData>(emptyForm)
  const [editingId, setEditingId] = useState<string | null>(null)

  const [showForm, setShowForm] = useState(false)
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [successNotice, setSuccessNotice] = useState('')
  const [pendingDeleteId, setPendingDeleteId] = useState<string | null>(null)
  // Announcement को title, message, status, priority और expiry से filter करने के लिए
  const [searchText, setSearchText] = useState('')
  const [statusFilter, setStatusFilter] = useState('all')
  const [priorityFilter, setPriorityFilter] = useState<'all' | 'urgent' | 'important' | 'normal'>('all')
  const [expiryFilter, setExpiryFilter] = useState<'all' | 'active' | 'expired'>('all')
  const [sortBy, setSortBy] = useState<'newest' | 'most_reads'>('newest')
  const [nowTs, setNowTs] = useState(() => Date.now())

  // Supabase से Exams और Announcements लोड करें
  async function loadData() {
    setLoading(true)
    setError('')

    try {
            const [announcementResult, readResult] =
        await Promise.all([
          supabase
            .from('announcements')
            .select('*')
            .order('created_at', { ascending: false }),

          supabase.rpc('get_announcement_read_counts'),
        ])

      if (announcementResult.error) throw announcementResult.error
      if (readResult.error) throw readResult.error

      setAnnouncements(
        (announcementResult.data ?? []) as Announcement[]
      )

      // Server-side RPC से हर Announcement के सटीक Read Counts (1000-row limit के बिना)
      const counts: Record<string, number> = {}

      for (const row of (readResult.data ?? []) as Array<{ announcement_id: string; read_count: number }>) {
        counts[row.announcement_id] = Number(row.read_count ?? 0)
      }

      setReadCounts(counts)
      setNowTs(Date.now())
    } catch (err: any) {
      setError(err.message || 'Data load नहीं हो सका।')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    let active = true
    Promise.resolve().then(() => {
      if (active) void loadData()
    })
    return () => { active = false }
  }, [])

  // नया Announcement Form खोलें
  function openNewForm() {
    setEditingId(null)
    setForm(emptyForm)
    setError('')
    setShowForm(true)
  }

  // पुराने Announcement का Data Form में भरें
  function openEditForm(item: Announcement) {
    setEditingId(item.id)

    setForm({
      title_hi: item.title_hi,
      title_en: item.title_en,
      body_hi: item.body_hi,
      body_en: item.body_en,
      priority: item.priority,
      audience_type: 'all',
      status:
        item.status === 'archived' ? 'draft' : item.status,
      scheduled_at: toDateTimeLocal(item.scheduled_at),
      expires_at: toDateTimeLocal(item.expires_at),
    })

    setError('')
    setShowForm(true)
  }

  // Form के Input की Value Update करें
  function updateField<K extends keyof FormData>(
    key: K,
    value: FormData[K]
  ) {
    setForm(previous => ({
      ...previous,
      [key]: value,
    }))
  }

  // Announcement Save करें और Publish होने पर FCM Push भेजें
  async function handleSave(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setError('')

    // Hindi और English दोनों का Content जरूरी है
    if (
      !form.title_hi.trim() ||
      !form.title_en.trim() ||
      !form.body_hi.trim() ||
      !form.body_en.trim()
    ) {
      setError('Hindi और English दोनों भाषाओं का Content भरें।')
      return
    }

    if (form.status === 'scheduled' && !form.scheduled_at) {
      setError('Scheduled Announcement के लिए Date और Time चुनें।')
      return
    }

    if (
      form.status === 'scheduled' &&
      new Date(form.scheduled_at).getTime() <= Date.now()
    ) {
      setError('Schedule का समय भविष्य में होना चाहिए।')
      return
    }

    if (
      form.expires_at &&
      new Date(form.expires_at).getTime() <= Date.now()
    ) {
      setError('Expiry Date और Time भविष्य में होना चाहिए।')
      return
    }

    if (
      form.status === 'scheduled' &&
      form.expires_at &&
      new Date(form.expires_at).getTime() <=
        new Date(form.scheduled_at).getTime()
    ) {
      setError('Expiry का समय Schedule के समय के बाद होना चाहिए।')
      return
    }

    setSaving(true)

    try {
      const {
        data: { user },
      } = await supabase.auth.getUser()

      if (!user) {
        throw new Error('Admin Login Session उपलब्ध नहीं है।')
      }

      const isPublishing = form.status === 'published'

      // पहले से Published Announcement को दोबारा Push नहीं भेजेंगे
      const wasAlreadyPublished = editingId
        ? announcements.find(item => item.id === editingId)?.status ===
          'published'
        : false

      // Database में Save होने वाला पूरा Data
      const payload = {
        title_hi: form.title_hi.trim(),
        title_en: form.title_en.trim(),
        body_hi: form.body_hi.trim(),
        body_en: form.body_en.trim(),

        priority: form.priority,
        audience_type: 'all',

        status: form.status,

        scheduled_at:
          form.status === 'scheduled'
            ? new Date(form.scheduled_at).toISOString()
            : null,

        published_at: isPublishing
          ? new Date().toISOString()
          : null,

        expires_at: form.expires_at
          ? new Date(form.expires_at).toISOString()
          : null,

        updated_at: new Date().toISOString(),
      }

      // Save हुए Announcement की ID प्राप्त करें
      let savedAnnouncementId = editingId

      if (editingId) {
        // पुराने Announcement को Update करें
        const { data, error: updateError } = await supabase
          .from('announcements')
          .update(payload)
          .eq('id', editingId)
          .select('id')
          .single()

        if (updateError) throw updateError

        savedAnnouncementId = data.id
      } else {
        // नया Announcement Insert करें
        const { data, error: insertError } = await supabase
          .from('announcements')
          .insert({
            ...payload,
            created_by: user.id,
          })
          .select('id')
          .single()

        if (insertError) throw insertError

        savedAnnouncementId = data.id
      }

      // केवल पहली बार Publish होने पर Push Notification भेजें
      let pushMessage = ''

      if (
        isPublishing &&
        !wasAlreadyPublished &&
        savedAnnouncementId
      ) {
        // Supabase Edge Function को Announcement ID भेजें
        const { data: pushData, error: pushError } =
          await supabase.functions.invoke(
            'send-push-notification',
            {
              body: {
                announcement_id: savedAnnouncementId,
              },
            }
          )

        // Push Function में कोई समस्या आई तो उसे अलग दिखाएँ
        if (pushError) {
          pushMessage =
            `Announcement Save हो गया, लेकिन Push Notification नहीं भेजी जा सकी। ${pushError.message}`
        } else if (pushData?.error) {
          pushMessage =
            `Announcement Save हो गया, लेकिन Push Notification में समस्या आई। ${pushData.error}`
        } else if (pushData?.sent > 0) {
          // सफल और असफल Push की संख्या Inline Banner में दिखाएँ
          setSuccessNotice(
            `Announcement Published! Total Devices: ${pushData.total_devices} · Sent: ${pushData.sent} · Failed: ${pushData.failed}`
          )
        } else {
          // Device Token उपलब्ध नहीं होने पर जानकारी दें
          pushMessage =
            pushData?.message ||
            'Announcement Publish हो गया, लेकिन कोई Registered Device Token नहीं मिला।'
        }
      } else {
        setSuccessNotice(
          editingId
            ? 'Announcement अपडेट हो गया है।'
            : 'Announcement सेव हो गया है।'
        )
      }

      // Form Reset करें
      setShowForm(false)
      setEditingId(null)
      setForm(emptyForm)

      // नवीनतम Data दोबारा Load करें
      await loadData()

      // Push Notification की समस्या हो तो Admin को दिखाएँ
      if (pushMessage) {
        setError(pushMessage)
      }
    } catch (err: any) {
      setError(
        err.message || 'Announcement Save नहीं हुआ।'
      )
    } finally {
      setSaving(false)
    }
  }

  // Announcement Delete करें (two-step inline confirmation ke baad)
  async function deleteAnnouncement(id: string) {
    setError('')
    setSuccessNotice('')

    try {
      const { error: deleteError } = await supabase
        .from('announcements')
        .delete()
        .eq('id', id)

      if (deleteError) throw deleteError

      setPendingDeleteId(null)
      setSuccessNotice('Announcement सफलतापूर्वक Delete हो गया।')
      await loadData()
    } catch (err: any) {
      setError(err.message || 'Delete नहीं हो सका।')
    }
  }

  // Status के अनुसार Badge Color
  function statusClass(status: string) {
    switch (status) {
      case 'published':
        return 'notification-status published'
      case 'scheduled':
        return 'notification-status scheduled'
      case 'archived':
        return 'notification-status archived'
      default:
        return 'notification-status draft'
    }
  }

  // Priority Label
  function priorityLabel(priority: string) {
    if (priority === 'urgent') return 'Urgent'
    if (priority === 'important') return 'Important'
    return 'Normal'
  }

  // Date को पढ़ने योग्य Format में दिखाएँ
  function formatDate(value: string | null) {
    if (!value) return '—'

    return new Date(value).toLocaleString('en-IN', {
      dateStyle: 'medium',
      timeStyle: 'short',
    })
  }

  const totalPublished = announcements.filter(
    item => item.status === 'published'
  ).length

  const totalScheduled = announcements.filter(
    item => item.status === 'scheduled'
  ).length

  const totalDrafts = announcements.filter(
    item => item.status === 'draft'
  ).length

  const totalArchived = announcements.filter(item => item.status === 'archived').length
  const totalReads = Object.values(readCounts).reduce((sum, count) => sum + count, 0)

  const hasActiveFilters =
    searchText.trim().length > 0 ||
    statusFilter !== 'all' ||
    priorityFilter !== 'all' ||
    expiryFilter !== 'all' ||
    sortBy !== 'newest'

  // Search, Status, Priority, Expiry और Sort के हिसाब से Announcement History दिखाएँ।
  const filteredAnnouncements = announcements
    .filter(item => {
      const query = searchText.trim().toLowerCase()
      const searchableText = [
        item.title_hi,
        item.title_en,
        item.body_hi,
        item.body_en,
        'सभी Students',
        priorityLabel(item.priority),
      ]
        .join(' ')
        .toLowerCase()
      const matchesSearch = !query || searchableText.includes(query)
      const matchesStatus = statusFilter === 'all' || item.status === statusFilter
      const matchesPriority =
        priorityFilter === 'all' || item.priority === priorityFilter
      const isExpired =
        item.expires_at !== null && new Date(item.expires_at).getTime() < nowTs
      const matchesExpiry =
        expiryFilter === 'all' ||
        (expiryFilter === 'expired' ? isExpired : !isExpired)
      return matchesSearch && matchesStatus && matchesPriority && matchesExpiry
    })
    .sort((a, b) => {
      if (sortBy === 'most_reads') {
        return (readCounts[b.id] ?? 0) - (readCounts[a.id] ?? 0)
      }
      return new Date(b.created_at).getTime() - new Date(a.created_at).getTime()
    })

  return (
    <div className="notifications-page step24-notifications-page">

      {/* Page Header */}
      <section className="step24-hero">
        <div className="step24-hero-copy">
          <span className="step24-eyebrow">TESTKOSH ADMIN COMMUNICATION</span>
          <h1><Bell size={27} /> Notifications Management</h1>
          <p>सभी Students के लिए announcements और scheduled notifications को एक जगह Manage करें।</p>
          <div className="step24-hero-meta">
            <span><i /> {totalPublished} Published</span><span>{totalScheduled} Scheduled</span><span>{announcements.length} Total Announcements</span>
          </div>
        </div>
        <div className="step24-hero-actions">
          <button className="step24-refresh-btn" onClick={() => void loadData()} disabled={loading}><RefreshCw size={16} className={loading ? 'step24-spin' : ''} /> Refresh</button>
          <button className="step24-create-btn" onClick={openNewForm}><Plus size={17} /> Create Announcement</button>
        </div>
      </section>

      {/* Error & Success Messages */}
      {error && (
        <div className="notification-error">
          <AlertCircle size={18} />
          <span>{error}</span>
          <button onClick={() => setError('')}>
            <X size={16} />
          </button>
        </div>
      )}
      {successNotice && (
        <div
          role="status"
          style={{
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            gap: 10,
            padding: '11px 14px',
            borderRadius: 12,
            background: 'var(--tk-success-bg)',
            color: 'var(--tk-success-text)',
            fontSize: 13,
            fontWeight: 600,
            marginBottom: 14,
          }}
        >
          <span style={{ display: 'inline-flex', alignItems: 'center', gap: 8 }}>
            <CheckCircle size={17} /> {successNotice}
          </span>
          <button
            type="button"
            onClick={() => setSuccessNotice('')}
            aria-label="Close notice"
            style={{ background: 'transparent', border: 0, color: 'inherit', cursor: 'pointer' }}
          >
            <X size={16} />
          </button>
        </div>
      )}

      {/* Summary Cards */}
      <div className="notification-stats step24-stats">
        <div className="notification-stat-card">
          <Bell size={23} />
          <div>
            <span>Total Announcements</span>
            <strong>{announcements.length}</strong>
          </div>
        </div>

        <div className="notification-stat-card">
          <CheckCircle size={23} />
          <div>
            <span>Published</span>
            <strong>{totalPublished}</strong>
          </div>
        </div>

        <div className="notification-stat-card">
          <CalendarClock size={23} />
          <div>
            <span>Scheduled</span>
            <strong>{totalScheduled}</strong>
          </div>
        </div>

        <div className="notification-stat-card">
          <Edit size={23} />
          <div>
            <span>Drafts</span>
            <strong>{totalDrafts}</strong>
          </div>
        </div>
        <div className="notification-stat-card step24-archived-stat"><AlertCircle size={23} /><div><span>Archived</span><strong>{totalArchived}</strong></div></div>
        <div className="notification-stat-card step24-reads-stat"><Eye size={23} /><div><span>Total Reads</span><strong>{totalReads}</strong></div></div>
      </div>

      {/* Create / Edit Form */}
      {showForm && (
        <div className="notification-form-card step24-form-card">
          <div className="notification-form-heading">
            <h3>
              {editingId ? 'Edit Announcement' : 'Create Announcement'}
            </h3>

            <button
              className="notification-close-btn"
              onClick={() => setShowForm(false)}
              type="button"
            >
              <X size={20} />
            </button>
          </div>

          <form onSubmit={handleSave}>
            <div className="notification-form-grid">

              <label>
                Title (Hindi)
                <input
                  value={form.title_hi}
                  onChange={e =>
                    updateField('title_hi', e.target.value)
                  }
                  placeholder="सूचना का शीर्षक"
                  required
                />
              </label>

              <label>
                Title (English)
                <input
                  value={form.title_en}
                  onChange={e =>
                    updateField('title_en', e.target.value)
                  }
                  placeholder="Announcement Title"
                  required
                />
              </label>

              <label className="notification-full-width">
                Message (Hindi)
                <textarea
                  rows={4}
                  value={form.body_hi}
                  onChange={e =>
                    updateField('body_hi', e.target.value)
                  }
                  placeholder="यहाँ हिंदी में सूचना लिखें..."
                  required
                />
              </label>

              <label className="notification-full-width">
                Message (English)
                <textarea
                  rows={4}
                  value={form.body_en}
                  onChange={e =>
                    updateField('body_en', e.target.value)
                  }
                  placeholder="Write announcement in English..."
                  required
                />
              </label>

              <label>
                Priority
                <select
                  value={form.priority}
                  onChange={e =>
                    updateField(
                      'priority',
                      e.target.value as FormData['priority']
                    )
                  }
                >
                  <option value="normal">Normal</option>
                  <option value="important">Important</option>
                  <option value="urgent">Urgent</option>
                </select>
              </label>

              <label>
                Target Audience
                <select
                  value={form.audience_type}
                  onChange={e =>
                    updateField(
                      'audience_type',
                      e.target.value as FormData['audience_type']
                    )
                  }
                >
                  <option value="all">All Students</option>
                    </select>
              </label>

              <label>
                Status
                <select
                  value={form.status}
                  onChange={e =>
                    updateField(
                      'status',
                      e.target.value as FormData['status']
                    )
                  }
                >
                  <option value="draft">Save as Draft</option>
                  <option value="published">Publish Now</option>
                  <option value="scheduled">Schedule</option>
                </select>
              </label>

              {form.status === 'scheduled' && (
                <label>
                  Schedule Date & Time
                  <input
                    type="datetime-local"
                    value={form.scheduled_at}
                    onChange={e =>
                      updateField('scheduled_at', e.target.value)
                    }
                    required
                  />
                </label>
              )}

              <label>
                Expiry Date & Time (Optional)
                <input
                  type="datetime-local"
                  value={form.expires_at}
                  onChange={e =>
                    updateField('expires_at', e.target.value)
                  }
                />
              </label>
            </div>

            <div className="notification-form-actions">
              <button
                type="button"
                className="notification-btn secondary"
                onClick={() => setShowForm(false)}
              >
                Cancel
              </button>

              <button
                type="submit"
                className="notification-btn primary"
                disabled={saving}
              >
                <Save size={17} />
                {saving ? 'Saving...' : 'Save Announcement'}
              </button>
            </div>
          </form>
        </div>
      )}

      {/* Announcements Table */}
      <div className="notification-table-card step24-table-card">
        <div className="step24-history-heading"><div><span className="step24-section-kicker">COMMUNICATION LOG</span><h3>Announcement History</h3><p>{filteredAnnouncements.length} of {announcements.length} announcements shown</p></div><span className="step24-history-total">{announcements.length} Records</span></div>
        <div className="step24-toolbar">
          <div className="step24-search"><Search size={17} /><input value={searchText} onChange={event => setSearchText(event.target.value)} placeholder="Search Hindi/English title or message..." aria-label="Search announcements" />{searchText && <button type="button" onClick={() => setSearchText('')} aria-label="Clear search"><X size={15} /></button>}</div>
          <div className="step24-status-filter"><label htmlFor="notification-status-filter">Status</label><select id="notification-status-filter" value={statusFilter} onChange={event => setStatusFilter(event.target.value)}><option value="all">All Status</option><option value="published">Published</option><option value="scheduled">Scheduled</option><option value="draft">Draft</option><option value="archived">Archived</option></select></div>
          <div className="step24-status-filter"><label htmlFor="notification-priority-filter">Priority</label><select id="notification-priority-filter" value={priorityFilter} onChange={event => setPriorityFilter(event.target.value as 'all' | 'urgent' | 'important' | 'normal')}><option value="all">All Priority</option><option value="urgent">Urgent</option><option value="important">Important</option><option value="normal">Normal</option></select></div>
          <div className="step24-status-filter"><label htmlFor="notification-expiry-filter">Validity</label><select id="notification-expiry-filter" value={expiryFilter} onChange={event => { setNowTs(Date.now()); setExpiryFilter(event.target.value as 'all' | 'active' | 'expired') }}><option value="all">All</option><option value="active">Active</option><option value="expired">Expired</option></select></div>
          <div className="step24-status-filter"><label htmlFor="notification-sort-filter">Sort</label><select id="notification-sort-filter" value={sortBy} onChange={event => setSortBy(event.target.value as 'newest' | 'most_reads')}><option value="newest">Newest</option><option value="most_reads">Most Reads</option></select></div>
          {hasActiveFilters && (
            <button
              type="button"
              className="step24-refresh-btn"
              onClick={() => {
                setSearchText('')
                setStatusFilter('all')
                setPriorityFilter('all')
                setExpiryFilter('all')
                setSortBy('newest')
              }}
            >
              Clear Filters
            </button>
          )}
        </div>

        {loading ? (
          <div className="notification-loading">
            Loading announcements...
          </div>
        ) : announcements.length === 0 ? (
          <div className="notification-empty step24-empty"><Bell size={28} /><strong>अभी कोई Announcement नहीं बनाया गया है।</strong><span>Create Announcement से पहली सूचना तैयार करें।</span><button onClick={openNewForm}><Plus size={15} /> Create Announcement</button></div>
        ) : filteredAnnouncements.length === 0 ? (
          <div className="notification-empty step24-empty"><Search size={28} /><strong>No matching announcements</strong><span>Search या Filter बदलकर देखें।</span><button onClick={() => { setSearchText(''); setStatusFilter('all'); setPriorityFilter('all'); setExpiryFilter('all'); setSortBy('newest') }}>Clear Search & Filter</button></div>
        ) : (
          <div className="notification-table-wrapper">
            <table className="notification-table">
              <thead>
                <tr>
                  <th>Announcement</th>
                  <th>Audience</th>
                  <th>Priority</th>
                  <th>Status</th>
                  <th>Read Count</th>
                  <th>Schedule / Publish</th>
                  <th>Actions</th>
                </tr>
              </thead>

              <tbody>
                {filteredAnnouncements.map(item => (
                  <tr key={item.id}>
                    <td>
                      <strong>{item.title_hi}</strong>
                      <small>{item.title_en}</small>
                    </td>

                    <td>सभी Students</td>

                    <td>
                      <span className={`notification-priority ${item.priority}`}>
                        {priorityLabel(item.priority)}
                      </span>
                    </td>

                    <td>
                      <span className={statusClass(item.status)}>
                        {item.status.toUpperCase()}
                      </span>
                    </td>

                    <td>
                      <span className="notification-read-count">
                        <Eye size={15} />
                        {readCounts[item.id] ?? 0}
                      </span>
                    </td>

                    <td>
                      {item.status === 'scheduled'
                        ? formatDate(item.scheduled_at)
                        : formatDate(item.published_at)}
                    </td>

                    <td>
                      <div className="notification-row-actions">
                        <button
                          title="Edit"
                          onClick={() => openEditForm(item)}
                        >
                          <Edit size={17} />
                        </button>

                        {pendingDeleteId === item.id ? (
                          <>
                            <button
                              type="button"
                              className="delete"
                              title="Confirm Delete"
                              onClick={() => void deleteAnnouncement(item.id)}
                              style={{ padding: '4px 8px', fontSize: 12, fontWeight: 700 }}
                            >
                              Delete?
                            </button>
                            <button
                              type="button"
                              title="Cancel"
                              onClick={() => setPendingDeleteId(null)}
                              style={{ padding: '4px 6px', fontSize: 12 }}
                            >
                              <X size={14} />
                            </button>
                          </>
                        ) : (
                          <button
                            title="Delete"
                            className="delete"
                            onClick={() => setPendingDeleteId(item.id)}
                          >
                            <Trash2 size={17} />
                          </button>
                        )}
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* जरूरी जानकारी */}
      <div className="notification-info step24-info">
        <AlertCircle size={18} />
        <p>
          यह Announcement सभी Students के लिए उपलब्ध होगा।
          Scheduled Announcements को समय पर Publish करने के लिए
          Server-side Scheduler अलग से Configure करना होगा।
        </p>
      </div>
    </div>
  )
}