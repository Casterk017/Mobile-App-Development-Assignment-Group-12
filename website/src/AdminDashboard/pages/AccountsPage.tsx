// Super Admin only: inspect accounts, assign departments to Admin accounts,
// create admin accounts, send password recovery emails, and delete accounts.
// Roles (Student, Admin, Super Admin) remain permanently fixed and never mix.
import { useState } from 'react'
import type { FormEvent } from 'react'
import { DEFAULT_ADMIN_DEPARTMENTS, accountService, departmentService } from '../../Database'
import type { DepartmentRecord, Profile, UserRole } from '../../Database'
import { loadAllReports } from '../api'
import { useProfile } from '../auth/auth'
import Icon from '../components/Icons'
import { ConfirmDialog, Modal } from '../components/Modal'
import { Avatar, Chip, CopyButton, EmptyState, ErrorBox, Spinner, StatusBadge } from '../components/Ui'
import { ROLE_LABEL, errorMessage, formatDateTime, formatDepartmentLabel } from '../format'
import { useAsync } from '../hooks/useAsync'
import { useLive } from '../live/live'

type AccountFilter = UserRole | 'all' | 'pending_admins'

function AssignDepartmentModal({
  target,
  departments,
  onClose,
  onSaved,
}: {
  target: Profile
  departments: DepartmentRecord[]
  onClose: () => void
  onSaved: (updated: Profile) => void
}) {
  const activeDepts = departments.filter((d) => d.isActive)
  const initialDept =
    target.department ??
    (target.requestedDepartment && activeDepts.some((d) => d.departmentKey === target.requestedDepartment)
      ? target.requestedDepartment
      : activeDepts[0]?.departmentKey ?? '')

  const [selectedDept, setSelectedDept] = useState<string>(initialDept)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const handleSave = async (e: FormEvent) => {
    e.preventDefault()
    setBusy(true)
    setError(null)
    try {
      const updated = await accountService.assignAdminDepartment(target.id, selectedDept || null)
      onSaved(updated)
    } catch (err) {
      setError(errorMessage(err))
      setBusy(false)
    }
  }

  return (
    <Modal
      title={target.department ? 'Change admin department' : 'Assign department'}
      subtitle={`${target.displayName} · ${target.email}`}
      onClose={busy ? () => undefined : onClose}
      width={480}
      footer={
        <>
          <button type="button" className="btn btn-secondary" onClick={onClose} disabled={busy}>
            Cancel
          </button>
          <button type="submit" form="assign-dept-form" className="btn btn-primary" disabled={busy}>
            {busy ? 'Saving…' : selectedDept ? 'Save department' : 'Unassign department'}
          </button>
        </>
      }
    >
      <form id="assign-dept-form" className="stack" onSubmit={(e) => void handleSave(e)}>
        {target.requestedDepartment && !target.department && (
          <div className="assign-hint">
            <Icon name="clock" size={16} />
            <span>
              Requested department during sign-up:{' '}
              <strong>{formatDepartmentLabel(target.requestedDepartment, departments)}</strong>
            </span>
          </div>
        )}

        <label className="field">
          <span>Department</span>
          <select value={selectedDept} onChange={(e) => setSelectedDept(e.target.value)} disabled={busy}>
            <option value="">Unassigned (pending approval / no dashboard access)</option>
            {departments.map((d) => {
              const disabled = !d.isActive && d.departmentKey !== target.department
              return (
                <option key={d.departmentKey} value={d.departmentKey} disabled={disabled}>
                  {d.displayLabel}
                  {!d.isActive ? ' (inactive)' : ''}
                </option>
              )
            })}
          </select>
        </label>

        <p className="muted">
          Account role is fixed as <strong>Admin</strong>. Assigning a department grants scoped access to that department&apos;s reports and student chats.
        </p>

        {error && (
          <p className="form-error" role="alert">
            {error}
          </p>
        )}
      </form>
    </Modal>
  )
}

function CreateAdminModal({
  departments,
  onClose,
  onCreated,
}: {
  departments: DepartmentRecord[]
  onClose: () => void
  onCreated: (created: Profile) => void
}) {
  const activeDepts = departments.filter((d) => d.isActive)
  const fallbackKeys = activeDepts.length > 0 ? activeDepts.map((d) => d.departmentKey) : [...DEFAULT_ADMIN_DEPARTMENTS]

  const [displayName, setDisplayName] = useState('')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [department, setDepartment] = useState(fallbackKeys[0] ?? '')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault()
    setError(null)
    if (!displayName.trim()) return setError('Enter the admin name.')
    if (!email.trim()) return setError('Enter an email address.')
    if (password.length < 8) return setError('Password must be at least 8 characters.')

    setBusy(true)
    try {
      const created = await accountService.createAdminAccount({
        displayName: displayName.trim(),
        email: email.trim(),
        password,
        department: department || null,
      })
      onCreated(created)
    } catch (err) {
      setError(errorMessage(err))
      setBusy(false)
    }
  }

  return (
    <Modal
      title="Create admin account"
      subtitle="Provision a new department administrator account directly."
      onClose={busy ? () => undefined : onClose}
      width={480}
      footer={
        <>
          <button type="button" className="btn btn-secondary" onClick={onClose} disabled={busy}>
            Cancel
          </button>
          <button type="submit" form="create-admin-form" className="btn btn-primary" disabled={busy}>
            {busy ? 'Creating…' : 'Create admin'}
          </button>
        </>
      }
    >
      <form id="create-admin-form" className="stack" onSubmit={(e) => void handleSubmit(e)}>
        <label className="field">
          <span>Full name</span>
          <input
            value={displayName}
            onChange={(e) => setDisplayName(e.target.value)}
            placeholder="e.g. Security Desk"
            maxLength={60}
            required
          />
        </label>

        <label className="field">
          <span>Email</span>
          <input
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder="admin@uts.edu.my"
            required
          />
        </label>

        <label className="field">
          <span>Temporary password (min 8 characters)</span>
          <input
            type="password"
            autoComplete="new-password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            minLength={8}
            required
          />
        </label>

        <label className="field">
          <span>Department</span>
          <select value={department} onChange={(e) => setDepartment(e.target.value)}>
            <option value="">Leave unassigned (assign later)</option>
            {(activeDepts.length > 0
              ? activeDepts
              : fallbackKeys.map((k) => ({ departmentKey: k, displayLabel: formatDepartmentLabel(k), isActive: true, createdAt: '' }))
            ).map((d) => (
              <option key={d.departmentKey} value={d.departmentKey}>
                {d.displayLabel}
              </option>
            ))}
          </select>
        </label>

        {error && (
          <p className="form-error" role="alert">
            {error}
          </p>
        )}
      </form>
    </Modal>
  )
}

export default function AccountsPage() {
  const me = useProfile()
  const live = useLive()
  const accounts = useAsync(() => accountService.listAllAccounts(), [live.accountsVersion])
  const departments = useAsync(() => departmentService.getAllDepartments(), [])
  const reports = useAsync(() => loadAllReports(500), [])

  const [filter, setFilter] = useState<AccountFilter>('all')
  const [search, setSearch] = useState('')
  const [details, setDetails] = useState<Profile | null>(null)
  const [assigning, setAssigning] = useState<Profile | null>(null)
  const [creating, setCreating] = useState(false)
  const [recovery, setRecovery] = useState<Profile | null>(null)
  const [removing, setRemoving] = useState<Profile | null>(null)

  const all = accounts.data ?? []
  const deptList = departments.data ?? []
  const isUnassignedAdmin = (a: Profile) => a.role === 'admin' && !a.department
  const pendingAdmins = all.filter(isUnassignedAdmin)

  const count = (f: AccountFilter) => {
    if (f === 'all') return all.length
    if (f === 'pending_admins') return pendingAdmins.length
    return all.filter((a) => a.role === f).length
  }

  const order: Record<UserRole, number> = { super_admin: 0, admin: 1, user: 2 }

  const q = search.trim().toLowerCase()
  const shown = all
    .filter((a) => {
      if (filter === 'all') return true
      if (filter === 'pending_admins') return isUnassignedAdmin(a)
      return a.role === filter
    })
    .filter(
      (a) =>
        !q ||
        a.displayName.toLowerCase().includes(q) ||
        a.publicAlias.toLowerCase().includes(q) ||
        a.email.toLowerCase().includes(q) ||
        a.id.toLowerCase().includes(q) ||
        (a.department ?? '').toLowerCase().includes(q) ||
        (a.requestedDepartment ?? '').toLowerCase().includes(q),
    )
    .sort((a, b) => {
      // Unassigned admins always bubble to the top so they are never missed.
      const pendingDiff = Number(isUnassignedAdmin(b)) - Number(isUnassignedAdmin(a))
      if (pendingDiff !== 0) return pendingDiff
      return order[a.role] - order[b.role] || a.displayName.localeCompare(b.displayName)
    })

  const tabs: { key: AccountFilter; label: string }[] = [
    { key: 'all', label: 'All' },
    { key: 'pending_admins', label: 'Pending approval' },
    { key: 'admin', label: 'Admins' },
    { key: 'user', label: 'Students' },
    { key: 'super_admin', label: 'Super Admin' },
  ]

  const canDelete = (a: Profile) => a.id !== me.id && a.role !== 'super_admin'

  const sendRecovery = (a: Profile) => setRecovery(a)

  return (
    <div className="stack">
      {pendingAdmins.length > 0 && (
        <section className="pending-banner" role="status">
          <span className="pending-banner-icon">
            <Icon name="alert" size={20} />
          </span>
          <div className="pending-banner-text">
            <strong>
              {pendingAdmins.length} admin {pendingAdmins.length === 1 ? 'account needs' : 'accounts need'} a department
            </strong>
            <span>New admins cannot enter the portal until you assign them to a department below.</span>
          </div>
          {filter !== 'pending_admins' && (
            <button type="button" className="btn btn-primary btn-sm" onClick={() => setFilter('pending_admins')}>
              Show pending ({pendingAdmins.length})
            </button>
          )}
        </section>
      )}

      <section className="card filters">
        <div className="acc-toolbar">
          <div className="tabs" role="tablist">
            {tabs.map((t) => (
              <button
                key={t.key}
                type="button"
                role="tab"
                aria-selected={filter === t.key}
                className={filter === t.key ? 'tab active' : 'tab'}
                onClick={() => setFilter(t.key)}
              >
                {t.label}
                <span className={t.key === 'pending_admins' && pendingAdmins.length > 0 ? 'tab-count tab-count-warn' : 'tab-count'}>
                  {count(t.key)}
                </span>
              </button>
            ))}
          </div>
          <button type="button" className="btn btn-primary btn-sm" onClick={() => setCreating(true)}>
            <Icon name="plus" size={16} /> Create admin
          </button>
        </div>

        <label className="search">
          <Icon name="search" size={18} />
          <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Search by name, email, department or ID…" aria-label="Search accounts" />
        </label>
      </section>

      <section className="card">
        {accounts.error ? (
          <ErrorBox message={accounts.error} onRetry={accounts.reload} />
        ) : !accounts.data ? (
          <Spinner label="Loading accounts…" />
        ) : shown.length === 0 ? (
          <EmptyState
            icon="users"
            title={filter === 'pending_admins' ? 'No pending admin approvals' : 'No accounts found'}
            text={filter === 'pending_admins' ? 'Every admin account currently has an assigned department.' : 'Try a different search or filter.'}
          />
        ) : (
          <ul className="acc-list">
            {shown.map((a) => (
              <li key={a.id} className={isUnassignedAdmin(a) ? 'acc-row acc-row-pending' : 'acc-row'}>
                <Avatar name={a.displayName} src={a.avatarUrl} size={44} />
                <div className="acc-main">
                  <strong>
                    {a.displayName}
                    {a.id === me.id && <em> (you)</em>}
                  </strong>
                  <small>{a.email}</small>
                </div>
                <div className="acc-chips">
                  <Chip tone={a.role === 'user' ? 'neutral' : 'primary'}>{ROLE_LABEL[a.role]}</Chip>
                  {a.role === 'admin' && a.department && <Chip>{formatDepartmentLabel(a.department, deptList)}</Chip>}
                  {isUnassignedAdmin(a) && <Chip tone="warn">Pending assignment</Chip>}
                  {isUnassignedAdmin(a) && a.requestedDepartment && (
                    <Chip>Requested: {formatDepartmentLabel(a.requestedDepartment, deptList)}</Chip>
                  )}
                </div>
                <div className="acc-actions">
                  {a.role === 'admin' && (
                    <button
                      type="button"
                      className={isUnassignedAdmin(a) ? 'btn btn-primary btn-sm' : 'btn btn-secondary btn-sm'}
                      onClick={() => setAssigning(a)}
                    >
                      <Icon name="sliders" size={15} /> {a.department ? 'Department' : 'Assign dept'}
                    </button>
                  )}
                  <button type="button" className="btn btn-secondary btn-sm" onClick={() => setDetails(a)}>
                    <Icon name="user" size={15} /> Details
                  </button>
                  <button type="button" className="btn btn-secondary btn-sm" onClick={() => sendRecovery(a)}>
                    <Icon name="mail" size={15} /> Recovery email
                  </button>
                  {canDelete(a) && (
                    <button type="button" className="btn btn-danger-ghost btn-sm" onClick={() => setRemoving(a)}>
                      <Icon name="trash" size={15} /> Delete
                    </button>
                  )}
                </div>
              </li>
            ))}
          </ul>
        )}
      </section>

      {details && (
        <Modal
          title={
            <div className="profile-top" style={{ marginTop: 0 }}>
              <Avatar name={details.displayName} src={details.avatarUrl} size={44} />
              <span>{details.displayName}</span>
            </div>
          }
          subtitle={
            <div className="chip-row">
              <Chip tone="primary">{ROLE_LABEL[details.role]}</Chip>
              {details.role === 'admin' && !details.department && <Chip tone="warn">Pending assignment</Chip>}
            </div>
          }
          onClose={() => setDetails(null)}
          footer={
            <>
              <button type="button" className="btn btn-secondary" onClick={() => setDetails(null)}>
                Close
              </button>
              <span className="spacer" />
              {details.role === 'admin' && (
                <button
                  type="button"
                  className="btn btn-primary"
                  onClick={() => {
                    const target = details
                    setDetails(null)
                    setAssigning(target)
                  }}
                >
                  {details.department ? 'Change department' : 'Assign department'}
                </button>
              )}
              <button type="button" className="btn btn-secondary" onClick={() => sendRecovery(details)}>
                Send recovery email
              </button>
              {canDelete(details) && (
                <button type="button" className="btn btn-danger" onClick={() => setRemoving(details)}>
                  Delete account
                </button>
              )}
            </>
          }
        >
          <dl className="facts">
            <div>
              <dt>Email</dt>
              <dd>{details.email}</dd>
            </div>
            <div>
              <dt>ID</dt>
              <dd>
                <code>{details.id}</code> <CopyButton value={details.id} label="Copy ID" />
              </dd>
            </div>
            <div>
              <dt>Chat alias</dt>
              <dd>{details.publicAlias}</dd>
            </div>
            {details.role === 'admin' && (
              <div>
                <dt>Department</dt>
                <dd>
                  {details.department ? (
                    formatDepartmentLabel(details.department, deptList)
                  ) : (
                    <span className="muted">Unassigned (pending approval)</span>
                  )}
                </dd>
              </div>
            )}
            {details.requestedDepartment && !details.department && (
              <div>
                <dt>Requested</dt>
                <dd>{formatDepartmentLabel(details.requestedDepartment, deptList)}</dd>
              </div>
            )}
            <div>
              <dt>Joined</dt>
              <dd>{formatDateTime(details.createdAt)}</dd>
            </div>
          </dl>
          <p className="muted">Passwords are private. Use “Send recovery email” and the person chooses a new one themselves.</p>

          {details.role !== 'super_admin' && (
            <>
              {(() => {
                const mine = (reports.data ?? []).filter((r) => (details.role === 'user' ? r.reporterId === details.id : r.resolvedBy === details.id))
                return (
                  <>
                    <h4>
                      {details.role === 'user' ? 'Reports submitted' : 'Reports resolved'}
                      {reports.data && <span className="tab-count">{mine.length}</span>}
                    </h4>
                    {!reports.data ? (
                      <Spinner />
                    ) : mine.length === 0 ? (
                      <p className="muted">None yet (checked the latest 500 reports).</p>
                    ) : (
                      <ul className="mini-list">
                        {mine.slice(0, 6).map((r) => (
                          <li key={r.id}>
                            <div className="mini-static">
                              <span>
                                <strong>{r.title}</strong>
                                <small>
                                  {r.reportCode} · {formatDateTime(r.createdAt)}
                                </small>
                              </span>
                              <StatusBadge status={r.status} />
                            </div>
                          </li>
                        ))}
                      </ul>
                    )}
                  </>
                )
              })()}
            </>
          )}
        </Modal>
      )}

      {assigning && (
        <AssignDepartmentModal
          target={assigning}
          departments={deptList}
          onClose={() => setAssigning(null)}
          onSaved={(updated) => {
            live.showToast(
              'success',
              updated.department ? 'Department assigned' : 'Department unassigned',
              updated.department
                ? `${updated.displayName} is now assigned to ${formatDepartmentLabel(updated.department, deptList)}.`
                : `${updated.displayName} no longer has an active department.`,
            )
            setAssigning(null)
            accounts.reload()
            void live.refreshPendingAdmins()
          }}
        />
      )}

      {creating && (
        <CreateAdminModal
          departments={deptList}
          onClose={() => setCreating(false)}
          onCreated={(created) => {
            live.showToast(
              'success',
              'Admin account created',
              created.department
                ? `${created.displayName} assigned to ${formatDepartmentLabel(created.department, deptList)}.`
                : `${created.displayName} created as unassigned.`,
            )
            setCreating(false)
            accounts.reload()
            void live.refreshPendingAdmins()
          }}
        />
      )}

      {recovery && (
        <ConfirmDialog
          title="Send password recovery email?"
          confirmLabel="Send email"
          message={
            <>
              <p>
                A reset link will be emailed to <strong>{recovery.email}</strong>. They choose a new password themselves, and you never see it.
              </p>
            </>
          }
          onCancel={() => setRecovery(null)}
          onConfirm={async () => {
            const sentTo = await accountService.sendAccountRecoveryEmail(recovery.email, `${window.location.origin}/reset-password`)
            live.showToast('success', 'Recovery email sent', sentTo)
            setRecovery(null)
          }}
        />
      )}

      {removing && (
        <ConfirmDialog
          title="Delete this account?"
          danger
          confirmLabel="Delete account"
          message={
            <>
              <p>
                <strong>{removing.displayName}</strong> ({removing.email}) will lose access immediately. This cannot be undone.
              </p>
              <p className="muted">Their reports and chat messages stay for the record and show as “Deleted user”.</p>
            </>
          }
          onCancel={() => setRemoving(null)}
          onConfirm={async () => {
            await accountService.deleteAccount(removing.id)
            live.showToast('success', 'Account deleted', removing.email)
            setRemoving(null)
            setDetails(null)
            accounts.reload()
            void live.refreshPendingAdmins()
          }}
        />
      )}
    </div>
  )
}
