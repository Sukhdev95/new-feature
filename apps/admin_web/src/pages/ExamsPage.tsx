
import { useEffect, useState } from 'react'
import { supabase } from '../lib/supabase'
import { Plus, Search, Pencil, Trash2, X, RefreshCw, Download } from 'lucide-react'

type Exam = {
  id: string
  name: string
  slug: string
  description: string | null
  category: string | null
  is_active: boolean
  sort_order: number
}

const emptyForm = {
  name: '',
  slug: '',
  description: '',
  category: 'Rajasthan Exams',
  sort_order: 0,
  is_active: true,
}

export default function ExamsPage() {
  const [exams, setExams] = useState<Exam[]>([])
  const [form, setForm] = useState(emptyForm)
  const [editingId, setEditingId] = useState<string | null>(null)
  const [showForm, setShowForm] = useState(false)
  const [search, setSearch] = useState('')
  const [statusFilter, setStatusFilter] = useState<'all' | 'active' | 'inactive'>('all')
  const [categoryFilter, setCategoryFilter] = useState('all')
  const [pendingDeleteId, setPendingDeleteId] = useState<string | null>(null)
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [message, setMessage] = useState('')

  // Supabase से सभी Exams प्राप्त करें
  async function loadExams() {
    setLoading(true)
    setMessage('')

    const { data, error } = await supabase
      .from('exams')
      .select('id, name, slug, description, category, is_active, sort_order')
      .order('sort_order', { ascending: true })

    if (error) {
      setMessage(`Exams Load Error: ${error.message}`)
    } else {
      setExams((data ?? []) as Exam[])
    }

    setLoading(false)
  }

  useEffect(() => {
    let active = true
    void supabase
      .from('exams')
      .select('id, name, slug, description, category, is_active, sort_order')
      .order('sort_order', { ascending: true })
      .then(({ data, error }) => {
        if (!active) return
        if (error) {
          setMessage(`Exams Load Error: ${error.message}`)
        } else {
          setExams((data ?? []) as Exam[])
        }
        setLoading(false)
      })
    return () => { active = false }
  }, [])

  // Exam Name से URL-friendly Slug बनाएँ
  function makeSlug(value: string) {
    return value
      .toLowerCase()
      .trim()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-|-$/g, '')
  }

  // नया Exam Form खोलें
  function openAddForm() {
    setEditingId(null)
    setForm(emptyForm)
    setShowForm(true)
    setMessage('')
  }

  // पुराने Exam का Data Edit Form में भरें
  function openEditForm(exam: Exam) {
    setEditingId(exam.id)
    setForm({
      name: exam.name,
      slug: exam.slug,
      description: exam.description ?? '',
      category: exam.category ?? '',
      sort_order: exam.sort_order,
      is_active: exam.is_active,
    })
    setShowForm(true)
    setMessage('')
  }

  // Exam को Insert या Update करें
  async function saveExam(e: React.FormEvent) {
    e.preventDefault()
    setSaving(true)
    setMessage('')

    const payload = {
      name: form.name.trim(),
      slug: form.slug.trim() || makeSlug(form.name),
      description: form.description.trim(),
      category: form.category.trim(),
      sort_order: Number(form.sort_order),
      is_active: form.is_active,
      updated_at: new Date().toISOString(),
    }

    const result = editingId
      ? await supabase.from('exams').update(payload).eq('id', editingId)
      : await supabase.from('exams').insert(payload)

    if (result.error) {
      setMessage(`Save Error: ${result.error.message}`)
    } else {
      setShowForm(false)
      setForm(emptyForm)
      setEditingId(null)
      await loadExams()
      setMessage(editingId ? 'Exam Updated Successfully.' : 'Exam Added Successfully.')
    }

    setSaving(false)
  }

  // Exam Delete (inline confirmation ke baad)
  async function deleteExam(exam: Exam) {
    const { error } = await supabase
      .from('exams')
      .delete()
      .eq('id', exam.id)

    setPendingDeleteId(null)
    if (error) {
      setMessage(`Delete Error: ${error.message}`)
    } else {
      setMessage(`"${exam.name}" Deleted Successfully.`)
      await loadExams()
    }
  }

  // Exam को Active / Inactive करें
  async function toggleStatus(exam: Exam) {
    const { error } = await supabase
      .from('exams')
      .update({
        is_active: !exam.is_active,
        updated_at: new Date().toISOString(),
      })
      .eq('id', exam.id)

    if (error) {
      setMessage(`Status Error: ${error.message}`)
    } else {
      await loadExams()
    }
  }

  const availableCategories = Array.from(
    new Set(
      exams
        .map((exam) => (exam.category ?? '').trim())
        .filter((cat) => cat.length > 0),
    ),
  ).sort()

  // Search, Category और Status Filter सभी को Loaded Exam List पर लागू करें।
  const searchedExams = exams.filter((exam) =>
    `${exam.name} ${exam.slug} ${exam.category ?? ''} ${exam.description ?? ''}`
      .toLowerCase()
      .includes(search.trim().toLowerCase()),
  )
  const filteredExams = searchedExams.filter((exam) => {
    const matchesCategory =
      categoryFilter === 'all' || (exam.category ?? '').trim() === categoryFilter
    if (!matchesCategory) return false
    if (statusFilter === 'active') return exam.is_active
    if (statusFilter === 'inactive') return !exam.is_active
    return true
  })
  const activeExamCount = exams.filter((exam) => exam.is_active).length
  const inactiveExamCount = exams.length - activeExamCount

  function escapeCsvCell(value: unknown) {
    const str = String(value ?? '')
    return /[",\n\r]/.test(str) ? `"${str.replace(/"/g, '""')}"` : str
  }

  function exportExamsCsv() {
    if (!filteredExams.length) return
    const headers = ['Exam Name', 'Slug', 'Category', 'Sort Order', 'Status', 'Description']
    const rows = filteredExams.map((exam) => [
      exam.name,
      exam.slug,
      exam.category ?? '',
      exam.sort_order,
      exam.is_active ? 'Active' : 'Inactive',
      exam.description ?? '',
    ])
    const csv = '\uFEFF' + [headers, ...rows].map((row) => row.map(escapeCsvCell).join(',')).join('\n')
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' })
    const url = URL.createObjectURL(blob)
    const link = document.createElement('a')
    link.href = url
    link.download = `testkosh-exams-${new Date().toISOString().slice(0, 10)}.csv`
    link.click()
    URL.revokeObjectURL(url)
  }

  return (
    <section className="exams-page">
      {/* STEP 22: Exam Management का Professional Header */}
      <div className="exams-hero">
        <div className="exams-hero-copy">
          <span className="exams-eyebrow">TESTKOSH • EXAM DIRECTORY</span>
          <h1>Exam Management</h1>
          <p>Rajasthan Competitive Exams को एक जगह से व्यवस्थित और Manage करें।</p>
          <div className="exams-hero-meta">
            <span><span className="exams-live-dot" /> Exam Workspace</span>
            <span>Manage • Organize • Publish</span>
          </div>
        </div>
        <button className="exam-add-button" onClick={openAddForm}>
          <Plus size={18} /> Add New Exam
        </button>
      </div>

      {/* कुल, Active और Inactive Exams की Live Summary */}
      <div className="exams-summary-grid">
        <div className="exams-summary-card exams-summary-total">
          <span>Total Exams</span>
          <strong>{exams.length}</strong>
          <small>सभी Registered Exams</small>
        </div>
        <div className="exams-summary-card">
          <span>Active Exams</span>
          <strong>{activeExamCount}</strong>
          <small>Students के लिए उपलब्ध</small>
        </div>
        <div className="exams-summary-card">
          <span>Inactive Exams</span>
          <strong>{inactiveExamCount}</strong>
          <small>अभी Disabled</small>
        </div>
        <div className="exams-summary-card">
          <span>Filtered Results</span>
          <strong>{filteredExams.length}</strong>
          <small>वर्तमान Search / Filter</small>
        </div>
      </div>

      <div className="exam-toolbar">
        <div className="exam-search">
          <Search size={18} />
          <input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Exam name, slug, category या description खोजें..."
            aria-label="Search exams"
          />
          {search && (
            <button
              type="button"
              className="exam-search-clear"
              onClick={() => setSearch('')}
              aria-label="Clear exam search"
              title="Clear Search"
            >
              <X size={15} />
            </button>
          )}
        </div>

        <div className="exam-toolbar-actions">
          <button
            type="button"
            className="exam-refresh-button"
            onClick={exportExamsCsv}
            disabled={loading || filteredExams.length === 0}
            title="Download filtered exams as CSV"
          >
            <Download size={16} />
            Export CSV
          </button>
          <button className="exam-refresh-button" onClick={loadExams} disabled={loading}>
            <RefreshCw size={17} className={loading ? 'exam-refresh-spinning' : ''} />
            {loading ? 'Loading...' : 'Refresh'}
          </button>
        </div>
      </div>

      {message && <div className="exam-message">{message}</div>}

      {showForm && (
        <form className="exam-form" onSubmit={saveExam}>
          <div className="exam-form-heading">
            <h2>{editingId ? 'Edit Exam' : 'Add New Exam'}</h2>
            <button type="button" onClick={() => setShowForm(false)}>
              <X size={20} />
            </button>
          </div>

          <label>Exam Name *</label>
          <input
            required
            value={form.name}
            onChange={(e) =>
              setForm({
                ...form,
                name: e.target.value,
                slug: makeSlug(e.target.value),
              })
            }
            placeholder="e.g. Rajasthan CET Graduate Level"
          />

          <label>Slug *</label>
          <input
            required
            value={form.slug}
            onChange={(e) => setForm({ ...form, slug: e.target.value })}
            placeholder="rajasthan-cet-graduate"
          />

          <label>Description</label>
          <textarea
            value={form.description}
            onChange={(e) => setForm({ ...form, description: e.target.value })}
            placeholder="Exam description..."
            rows={3}
          />

          <label>Category</label>
          <input
            value={form.category}
            onChange={(e) => setForm({ ...form, category: e.target.value })}
            placeholder="Rajasthan Exams"
          />

          <label>Display Order</label>
          <input
            type="number"
            value={form.sort_order}
            onChange={(e) =>
              setForm({ ...form, sort_order: Number(e.target.value) })
            }
          />

          <label className="exam-checkbox">
            <input
              type="checkbox"
              checked={form.is_active}
              onChange={(e) =>
                setForm({ ...form, is_active: e.target.checked })
              }
            />
            Active Exam
          </label>

          <div className="exam-form-actions">
            <button
              type="button"
              className="exam-cancel-button"
              onClick={() => setShowForm(false)}
            >
              Cancel
            </button>
            <button className="exam-save-button" disabled={saving}>
              {saving ? 'Saving...' : 'Save Exam'}
            </button>
          </div>
        </form>
      )}

      <div className="exams-filter-row">
        <div className="exams-filter-label">
          <strong>Exam Status</strong>
          <span>List को Status के अनुसार Filter करें</span>
        </div>
        <div className="exams-filter-group" role="group" aria-label="Filter exams by status">
          <button type="button" className={statusFilter === 'all' ? 'active' : ''} onClick={() => setStatusFilter('all')}>
            All <span>{exams.length}</span>
          </button>
          <button type="button" className={statusFilter === 'active' ? 'active' : ''} onClick={() => setStatusFilter('active')}>
            Active <span>{activeExamCount}</span>
          </button>
          <button type="button" className={statusFilter === 'inactive' ? 'active' : ''} onClick={() => setStatusFilter('inactive')}>
            Inactive <span>{inactiveExamCount}</span>
          </button>
          {availableCategories.length > 1 && (
            <select
              aria-label="Filter exams by category"
              value={categoryFilter}
              onChange={(e) => setCategoryFilter(e.target.value)}
              style={{
                padding: '7px 10px',
                borderRadius: 9,
                border: '1px solid var(--admin-input-border)',
                background: 'var(--admin-surface)',
                color: 'var(--admin-text)',
                fontSize: 12.5,
                fontWeight: 600,
              }}
            >
              <option value="all">All Categories</option>
              {availableCategories.map((cat) => (
                <option key={cat} value={cat}>{cat}</option>
              ))}
            </select>
          )}
        </div>
      </div>

      <div className="exam-table-card">
        <div className="exam-table-heading">
          <h2>All Exams</h2>
          <span>{filteredExams.length} Exams</span>
        </div>

        {loading ? (
          <p className="exam-empty">Loading Exams...</p>
        ) : filteredExams.length === 0 ? (
          <div className="exam-empty exams-empty-state">
            <Search size={25} />
            <strong>No Exams Found</strong>
            <span>आपकी Search या Filter से कोई Exam Match नहीं हुआ।</span>
            {(search || statusFilter !== 'all' || categoryFilter !== 'all') && (
              <button
                type="button"
                onClick={() => {
                  setSearch('')
                  setStatusFilter('all')
                  setCategoryFilter('all')
                }}
              >
                Clear Search & Filters
              </button>
            )}
          </div>
        ) : (
          <div className="exam-table-scroll">
            <table className="exam-table">
              <thead>
                <tr>
                  <th>Exam Name</th>
                  <th>Category</th>
                  <th>Order</th>
                  <th>Status</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {filteredExams.map((exam) => (
                  <tr key={exam.id}>
                    <td>
                      <strong>{exam.name}</strong>
                      <small>{exam.slug}</small>
                    </td>
                    <td>{exam.category || '-'}</td>
                    <td>{exam.sort_order}</td>
                    <td>
                      <button
                        className={`exam-status ${exam.is_active ? 'status-active' : 'status-inactive'}`}
                        onClick={() => toggleStatus(exam)}
                      >
                        {exam.is_active ? 'Active' : 'Inactive'}
                      </button>
                    </td>
                    <td>
                      <div className="exam-actions">
                        <button
                          title="Edit Exam"
                          onClick={() => openEditForm(exam)}
                        >
                          <Pencil size={17} />
                        </button>
                        {pendingDeleteId === exam.id ? (
                          <>
                            <button
                              type="button"
                              title="Confirm Delete"
                              className="exam-delete"
                              onClick={() => void deleteExam(exam)}
                              style={{ padding: '4px 8px', fontSize: 12, fontWeight: 700 }}
                            >
                              Delete?
                            </button>
                            <button
                              type="button"
                              title="Cancel"
                              onClick={() => setPendingDeleteId(null)}
                            >
                              <X size={15} />
                            </button>
                          </>
                        ) : (
                          <button
                            title="Delete Exam"
                            className="exam-delete"
                            onClick={() => setPendingDeleteId(exam.id)}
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
    </section>
  )
}