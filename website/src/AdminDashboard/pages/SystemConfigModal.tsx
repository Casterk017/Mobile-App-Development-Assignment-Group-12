// Super Admin modal to add, edit, activate/deactivate, and safely delete
// report categories and admin departments.
import { useState } from 'react'
import type { FormEvent } from 'react'
import { DatabaseException, categoryService, departmentService } from '../../Database'
import type { CategoryMapping, DepartmentRecord } from '../../Database'
import Icon from '../components/Icons'
import { ConfirmDialog, Modal } from '../components/Modal'
import { Chip, EmptyState, ErrorBox, Spinner } from '../components/Ui'
import { errorMessage, formatDepartmentLabel } from '../format'
import { useAsync } from '../hooks/useAsync'
import { useLive } from '../live/live'

type ConfigTab = 'categories' | 'departments'

function slugifyKey(label: string): string {
  return label
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '')
    .slice(0, 40)
}

export default function SystemConfigModal({
  onClose,
  onChanged,
}: {
  onClose: () => void
  onChanged: () => void
}) {
  const live = useLive()
  const [tab, setTab] = useState<ConfigTab>('categories')

  const categories = useAsync(() => categoryService.getAllCategoryMappings(), [])
  const departments = useAsync(() => departmentService.getAllDepartments(), [])

  // ---- Add Category state ----
  const [newCatLabel, setNewCatLabel] = useState('')
  const [newCatKey, setNewCatKey] = useState('')
  const [catKeyTouched, setCatKeyTouched] = useState(false)
  const [newCatDept, setNewCatDept] = useState('')
  const [catFormBusy, setCatFormBusy] = useState(false)
  const [catFormError, setCatFormError] = useState<string | null>(null)

  // ---- Inline Edit Category state ----
  const [editingCatKey, setEditingCatKey] = useState<string | null>(null)
  const [editCatLabel, setEditCatLabel] = useState('')
  const [editCatDept, setEditCatDept] = useState('')
  const [catRowBusy, setCatRowBusy] = useState<string | null>(null)
  const [catActionError, setCatActionError] = useState<string | null>(null)
  const [deletingCat, setDeletingCat] = useState<CategoryMapping | null>(null)

  // ---- Add Department state ----
  const [newDeptLabel, setNewDeptLabel] = useState('')
  const [newDeptKey, setNewDeptKey] = useState('')
  const [deptKeyTouched, setDeptKeyTouched] = useState(false)
  const [deptFormBusy, setDeptFormBusy] = useState(false)
  const [deptFormError, setDeptFormError] = useState<string | null>(null)

  // ---- Inline Edit Department state ----
  const [editingDeptKey, setEditingDeptKey] = useState<string | null>(null)
  const [editDeptLabel, setEditDeptLabel] = useState('')
  const [deptRowBusy, setDeptRowBusy] = useState<string | null>(null)
  const [deptActionError, setDeptActionError] = useState<string | null>(null)
  const [deletingDept, setDeletingDept] = useState<DepartmentRecord | null>(null)

  const allDepts = departments.data ?? []
  const activeDepts = allDepts.filter((d) => d.isActive)
  const effectiveNewCatDept = newCatDept || activeDepts[0]?.departmentKey || allDepts[0]?.departmentKey || 'facilities'

  const reloadAll = () => {
    categories.reload()
    departments.reload()
    onChanged()
  }

  // ---- Category Handlers ----
  const handleAddCategory = async (e: FormEvent) => {
    e.preventDefault()
    setCatFormError(null)
    const label = newCatLabel.trim()
    const key = (catKeyTouched ? newCatKey : slugifyKey(label)).trim().toLowerCase()
    if (!label) return setCatFormError('Enter a category name.')
    if (!key) return setCatFormError('Enter a valid key (letters, numbers, underscores).')
    if (!effectiveNewCatDept) return setCatFormError('Select a department for this category.')

    setCatFormBusy(true)
    try {
      await categoryService.createCategoryMapping(key, label, effectiveNewCatDept)
      setNewCatLabel('')
      setNewCatKey('')
      setCatKeyTouched(false)
      live.showToast('success', 'Category added', `"${label}" now routes to ${formatDepartmentLabel(effectiveNewCatDept, allDepts)}.`)
      reloadAll()
    } catch (err) {
      setCatFormError(errorMessage(err))
    } finally {
      setCatFormBusy(false)
    }
  }

  const startEditCategory = (cat: CategoryMapping) => {
    setCatActionError(null)
    setEditingCatKey(cat.categoryKey)
    setEditCatLabel(cat.displayLabel)
    setEditCatDept(cat.department)
  }

  const saveEditCategory = async (cat: CategoryMapping) => {
    setCatActionError(null)
    if (!editCatLabel.trim()) return setCatActionError('Category name cannot be empty.')
    setCatRowBusy(cat.categoryKey)
    try {
      await categoryService.updateCategoryMapping(cat.categoryKey, {
        displayLabel: editCatLabel.trim(),
        department: editCatDept,
      })
      setEditingCatKey(null)
      live.showToast('success', 'Category updated', `"${editCatLabel.trim()}" saved.`)
      reloadAll()
    } catch (err) {
      setCatActionError(errorMessage(err))
    } finally {
      setCatRowBusy(null)
    }
  }

  const toggleCategory = async (cat: CategoryMapping) => {
    setCatActionError(null)
    setCatRowBusy(cat.categoryKey)
    try {
      await categoryService.toggleCategoryActive(cat.categoryKey, !cat.isActive)
      live.showToast(
        'success',
        cat.isActive ? 'Category deactivated' : 'Category activated',
        cat.isActive
          ? `"${cat.displayLabel}" is hidden from new reports while keeping historical records intact.`
          : `"${cat.displayLabel}" is now available in new reports.`,
      )
      reloadAll()
    } catch (err) {
      setCatActionError(errorMessage(err))
    } finally {
      setCatRowBusy(null)
    }
  }

  // ---- Department Handlers ----
  const handleAddDepartment = async (e: FormEvent) => {
    e.preventDefault()
    setDeptFormError(null)
    const label = newDeptLabel.trim()
    const key = (deptKeyTouched ? newDeptKey : slugifyKey(label)).trim().toLowerCase()
    if (!label) return setDeptFormError('Enter a department name.')
    if (!key) return setDeptFormError('Enter a valid key (letters, numbers, underscores).')

    setDeptFormBusy(true)
    try {
      await departmentService.createDepartment(key, label)
      setNewDeptLabel('')
      setNewDeptKey('')
      setDeptKeyTouched(false)
      live.showToast('success', 'Department added', `"${label}" is now available for categories and admin assignment.`)
      reloadAll()
    } catch (err) {
      setDeptFormError(errorMessage(err))
    } finally {
      setDeptFormBusy(false)
    }
  }

  const startEditDepartment = (dept: DepartmentRecord) => {
    setDeptActionError(null)
    setEditingDeptKey(dept.departmentKey)
    setEditDeptLabel(dept.displayLabel)
  }

  const saveEditDepartment = async (dept: DepartmentRecord) => {
    setDeptActionError(null)
    if (!editDeptLabel.trim()) return setDeptActionError('Department name cannot be empty.')
    setDeptRowBusy(dept.departmentKey)
    try {
      await departmentService.updateDepartment(dept.departmentKey, {
        displayLabel: editDeptLabel.trim(),
      })
      setEditingDeptKey(null)
      live.showToast('success', 'Department renamed', `"${editDeptLabel.trim()}" saved.`)
      reloadAll()
    } catch (err) {
      setDeptActionError(errorMessage(err))
    } finally {
      setDeptRowBusy(null)
    }
  }

  const toggleDepartment = async (dept: DepartmentRecord) => {
    setDeptActionError(null)
    setDeptRowBusy(dept.departmentKey)
    try {
      await departmentService.updateDepartment(dept.departmentKey, { isActive: !dept.isActive })
      live.showToast(
        'success',
        dept.isActive ? 'Department deactivated' : 'Department activated',
        dept.isActive
          ? `"${dept.displayLabel}" is archived and hidden from new assignments.`
          : `"${dept.displayLabel}" is active again.`,
      )
      reloadAll()
    } catch (err) {
      setDeptActionError(errorMessage(err))
    } finally {
      setDeptRowBusy(null)
    }
  }

  return (
    <Modal
      title="Categories & departments"
      subtitle="Manage report categories, routing rules, and admin departments. Roles (Student, Admin, Super Admin) remain fixed."
      onClose={onClose}
      width={720}
      footer={
        <button type="button" className="btn btn-secondary" onClick={onClose}>
          Done
        </button>
      }
    >
      <div className="tabs" role="tablist" aria-label="System configuration tabs">
        <button
          type="button"
          role="tab"
          aria-selected={tab === 'categories'}
          className={tab === 'categories' ? 'tab active' : 'tab'}
          onClick={() => setTab('categories')}
        >
          Report categories
          {categories.data && <span className="tab-count">{categories.data.length}</span>}
        </button>
        <button
          type="button"
          role="tab"
          aria-selected={tab === 'departments'}
          className={tab === 'departments' ? 'tab active' : 'tab'}
          onClick={() => setTab('departments')}
        >
          Admin departments
          {departments.data && <span className="tab-count">{departments.data.length}</span>}
        </button>
      </div>

      {tab === 'categories' ? (
        <div className="stack">
          <form className="config-add-box" onSubmit={(e) => void handleAddCategory(e)}>
            <div className="config-add-grid">
              <label className="field">
                <span>Category name</span>
                <input
                  value={newCatLabel}
                  onChange={(e) => {
                    setNewCatLabel(e.target.value)
                    if (!catKeyTouched) setNewCatKey(slugifyKey(e.target.value))
                  }}
                  placeholder="e.g. Wi-Fi & Network"
                  maxLength={80}
                />
              </label>
              <label className="field">
                <span>Key (auto)</span>
                <input
                  value={newCatKey}
                  onChange={(e) => {
                    setCatKeyTouched(true)
                    setNewCatKey(e.target.value.toLowerCase().replace(/[^a-z0-9_]/g, ''))
                  }}
                  placeholder="wifi_network"
                  maxLength={40}
                />
              </label>
              <label className="field">
                <span>Routed department</span>
                <select
                  value={effectiveNewCatDept}
                  onChange={(e) => setNewCatDept(e.target.value)}
                  disabled={activeDepts.length === 0}
                >
                  {activeDepts.map((d) => (
                    <option key={d.departmentKey} value={d.departmentKey}>
                      {d.displayLabel}
                    </option>
                  ))}
                </select>
              </label>
            </div>
            <div className="config-add-foot">
              <small className="muted">Students see active categories when submitting new reports.</small>
              <button type="submit" className="btn btn-primary btn-sm" disabled={catFormBusy || activeDepts.length === 0}>
                <Icon name="plus" size={16} />
                {catFormBusy ? 'Adding…' : 'Add category'}
              </button>
            </div>
            {catFormError && (
              <p className="form-error" role="alert">
                {catFormError}
              </p>
            )}
          </form>

          {catActionError && <ErrorBox message={catActionError} />}

          {categories.error ? (
            <ErrorBox message={categories.error} onRetry={categories.reload} />
          ) : !categories.data ? (
            <Spinner label="Loading categories…" />
          ) : categories.data.length === 0 ? (
            <EmptyState icon="sliders" title="No categories yet" text="Add your first report category above." />
          ) : (
            <ul className="config-list">
              {categories.data.map((cat) => {
                const isEditing = editingCatKey === cat.categoryKey
                const busy = catRowBusy === cat.categoryKey
                return (
                  <li key={cat.categoryKey} className={cat.isActive ? 'config-row' : 'config-row is-inactive'}>
                    {isEditing ? (
                      <div className="config-edit-row">
                        <input
                          value={editCatLabel}
                          onChange={(e) => setEditCatLabel(e.target.value)}
                          placeholder="Category name"
                          maxLength={80}
                          aria-label="Category name"
                        />
                        <select
                          value={editCatDept}
                          onChange={(e) => setEditCatDept(e.target.value)}
                          aria-label="Routed department"
                        >
                          {allDepts.map((d) => (
                            <option key={d.departmentKey} value={d.departmentKey}>
                              {d.displayLabel}
                              {!d.isActive ? ' (inactive)' : ''}
                            </option>
                          ))}
                        </select>
                        <div className="config-row-actions">
                          <button
                            type="button"
                            className="btn btn-primary btn-sm"
                            disabled={busy}
                            onClick={() => void saveEditCategory(cat)}
                          >
                            {busy ? 'Saving…' : 'Save'}
                          </button>
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            disabled={busy}
                            onClick={() => setEditingCatKey(null)}
                          >
                            Cancel
                          </button>
                        </div>
                      </div>
                    ) : (
                      <>
                        <div className="config-row-main">
                          <div className="config-row-title">
                            <strong>{cat.displayLabel}</strong>
                            <code>{cat.categoryKey}</code>
                            {!cat.isActive && <Chip tone="warn">Inactive</Chip>}
                          </div>
                          <small className="muted">
                            Routes to <strong>{formatDepartmentLabel(cat.department, allDepts)}</strong>
                          </small>
                        </div>
                        <div className="config-row-actions">
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            disabled={busy}
                            onClick={() => startEditCategory(cat)}
                            title="Edit category"
                          >
                            <Icon name="edit" size={14} /> Edit
                          </button>
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            disabled={busy}
                            onClick={() => void toggleCategory(cat)}
                          >
                            {cat.isActive ? 'Deactivate' : 'Activate'}
                          </button>
                          <button
                            type="button"
                            className="icon-btn danger"
                            disabled={busy}
                            onClick={() => setDeletingCat(cat)}
                            aria-label={`Delete ${cat.displayLabel}`}
                            title="Delete category"
                          >
                            <Icon name="trash" size={16} />
                          </button>
                        </div>
                      </>
                    )}
                  </li>
                )
              })}
            </ul>
          )}
        </div>
      ) : (
        <div className="stack">
          <form className="config-add-box" onSubmit={(e) => void handleAddDepartment(e)}>
            <div className="config-add-grid config-add-grid-2">
              <label className="field">
                <span>Department name</span>
                <input
                  value={newDeptLabel}
                  onChange={(e) => {
                    setNewDeptLabel(e.target.value)
                    if (!deptKeyTouched) setNewDeptKey(slugifyKey(e.target.value))
                  }}
                  placeholder="e.g. IT Support"
                  maxLength={60}
                />
              </label>
              <label className="field">
                <span>Key (auto)</span>
                <input
                  value={newDeptKey}
                  onChange={(e) => {
                    setDeptKeyTouched(true)
                    setNewDeptKey(e.target.value.toLowerCase().replace(/[^a-z0-9_]/g, ''))
                  }}
                  placeholder="it_support"
                  maxLength={40}
                />
              </label>
            </div>
            <div className="config-add-foot">
              <small className="muted">Active departments can be assigned to Admin accounts and report categories.</small>
              <button type="submit" className="btn btn-primary btn-sm" disabled={deptFormBusy}>
                <Icon name="plus" size={16} />
                {deptFormBusy ? 'Adding…' : 'Add department'}
              </button>
            </div>
            {deptFormError && (
              <p className="form-error" role="alert">
                {deptFormError}
              </p>
            )}
          </form>

          {deptActionError && <ErrorBox message={deptActionError} />}

          {departments.error ? (
            <ErrorBox message={departments.error} onRetry={departments.reload} />
          ) : !departments.data ? (
            <Spinner label="Loading departments…" />
          ) : departments.data.length === 0 ? (
            <EmptyState icon="sliders" title="No departments yet" text="Add your first admin department above." />
          ) : (
            <ul className="config-list">
              {departments.data.map((dept) => {
                const isEditing = editingDeptKey === dept.departmentKey
                const busy = deptRowBusy === dept.departmentKey
                const catCount = (categories.data ?? []).filter((c) => c.department === dept.departmentKey).length
                return (
                  <li key={dept.departmentKey} className={dept.isActive ? 'config-row' : 'config-row is-inactive'}>
                    {isEditing ? (
                      <div className="config-edit-row">
                        <input
                          value={editDeptLabel}
                          onChange={(e) => setEditDeptLabel(e.target.value)}
                          placeholder="Department name"
                          maxLength={60}
                          aria-label="Department name"
                        />
                        <div className="config-row-actions">
                          <button
                            type="button"
                            className="btn btn-primary btn-sm"
                            disabled={busy}
                            onClick={() => void saveEditDepartment(dept)}
                          >
                            {busy ? 'Saving…' : 'Save'}
                          </button>
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            disabled={busy}
                            onClick={() => setEditingDeptKey(null)}
                          >
                            Cancel
                          </button>
                        </div>
                      </div>
                    ) : (
                      <>
                        <div className="config-row-main">
                          <div className="config-row-title">
                            <strong>{dept.displayLabel}</strong>
                            <code>{dept.departmentKey}</code>
                            {!dept.isActive && <Chip tone="warn">Inactive</Chip>}
                          </div>
                          <small className="muted">
                            {catCount} {catCount === 1 ? 'category' : 'categories'} routed here
                          </small>
                        </div>
                        <div className="config-row-actions">
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            disabled={busy}
                            onClick={() => startEditDepartment(dept)}
                            title="Rename department"
                          >
                            <Icon name="edit" size={14} /> Rename
                          </button>
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            disabled={busy}
                            onClick={() => void toggleDepartment(dept)}
                          >
                            {dept.isActive ? 'Deactivate' : 'Activate'}
                          </button>
                          <button
                            type="button"
                            className="icon-btn danger"
                            disabled={busy}
                            onClick={() => setDeletingDept(dept)}
                            aria-label={`Delete ${dept.displayLabel}`}
                            title="Delete department"
                          >
                            <Icon name="trash" size={16} />
                          </button>
                        </div>
                      </>
                    )}
                  </li>
                )
              })}
            </ul>
          )}
        </div>
      )}

      {deletingCat && (
        <ConfirmDialog
          title={`Delete "${deletingCat.displayLabel}"?`}
          danger
          confirmLabel="Delete category"
          message={
            <>
              <p>
                Permanently remove category <strong>{deletingCat.displayLabel}</strong> (<code>{deletingCat.categoryKey}</code>)?
              </p>
              <p className="muted">
                If any historical reports already use this category, deletion will be blocked to protect report history — use <strong>Deactivate</strong> instead.
              </p>
            </>
          }
          onCancel={() => setDeletingCat(null)}
          onConfirm={async () => {
            try {
              await categoryService.deleteCategoryMapping(deletingCat.categoryKey)
              live.showToast('success', 'Category deleted', `"${deletingCat.displayLabel}" was removed.`)
              setDeletingCat(null)
              reloadAll()
            } catch (err) {
              if (err instanceof DatabaseException && err.code === 'category_in_use') {
                throw new Error(err.message)
              }
              throw new Error(errorMessage(err))
            }
          }}
        />
      )}

      {deletingDept && (
        <ConfirmDialog
          title={`Delete "${deletingDept.displayLabel}"?`}
          danger
          confirmLabel="Delete department"
          message={
            <>
              <p>
                Permanently remove department <strong>{deletingDept.displayLabel}</strong> (<code>{deletingDept.departmentKey}</code>)?
              </p>
              <p className="muted">
                If any admins, categories, or student chats still reference this department, deletion will be blocked — reassign them or use <strong>Deactivate</strong> instead.
              </p>
            </>
          }
          onCancel={() => setDeletingDept(null)}
          onConfirm={async () => {
            try {
              await departmentService.deleteDepartment(deletingDept.departmentKey)
              live.showToast('success', 'Department deleted', `"${deletingDept.displayLabel}" was removed.`)
              setDeletingDept(null)
              reloadAll()
            } catch (err) {
              if (err instanceof DatabaseException && err.code === 'department_in_use') {
                throw new Error(err.message)
              }
              throw new Error(errorMessage(err))
            }
          }}
        />
      )}
    </Modal>
  )
}
