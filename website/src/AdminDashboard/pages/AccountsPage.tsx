// Super Admin only: see every account, send a password recovery email, delete, view details.
import { useState } from 'react'
import { accountService } from '../../Database'
import type { Profile, UserRole } from '../../Database'
import { loadAllReports } from '../api'
import { useProfile } from '../auth/auth'
import Icon from '../components/Icons'
import { ConfirmDialog, Modal } from '../components/Modal'
import { Avatar, Chip, CopyButton, EmptyState, ErrorBox, Spinner, StatusBadge } from '../components/Ui'
import { DEPARTMENT_LABEL, ROLE_LABEL, formatDateTime } from '../format'
import { useAsync } from '../hooks/useAsync'
import { useLive } from '../live/live'

type RoleFilter = UserRole | 'all'

export default function AccountsPage() {
  const me = useProfile()
  const live = useLive()
  const accounts = useAsync(() => accountService.listAllAccounts(), [])
  const reports = useAsync(() => loadAllReports(500), [])

  const [filter, setFilter] = useState<RoleFilter>('all')
  const [search, setSearch] = useState('')
  const [details, setDetails] = useState<Profile | null>(null)
  const [recovery, setRecovery] = useState<Profile | null>(null)
  const [removing, setRemoving] = useState<Profile | null>(null)

  const all = accounts.data ?? []
  const count = (r: RoleFilter) => (r === 'all' ? all.length : all.filter((a) => a.role === r).length)
  const order: Record<UserRole, number> = { super_admin: 0, admin: 1, user: 2 }

  const q = search.trim().toLowerCase()
  const shown = all
    .filter((a) => filter === 'all' || a.role === filter)
    .filter(
      (a) =>
        !q ||
        a.displayName.toLowerCase().includes(q) ||
        a.publicAlias.toLowerCase().includes(q) ||
        a.email.toLowerCase().includes(q) ||
        a.id.toLowerCase().includes(q),
    )
    .sort((a, b) => order[a.role] - order[b.role] || a.displayName.localeCompare(b.displayName))

  const tabs: { key: RoleFilter; label: string }[] = [
    { key: 'all', label: 'All' },
    { key: 'admin', label: 'Admins' },
    { key: 'user', label: 'Students' },
    { key: 'super_admin', label: 'Super Admin' },
  ]

  const canDelete = (a: Profile) => a.id !== me.id && a.role !== 'super_admin'

  const sendRecovery = (a: Profile) => setRecovery(a)

  return (
    <div className="stack">
      <section className="card filters">
        <div className="tabs" role="tablist">
          {tabs.map((t) => (
            <button key={t.key} type="button" role="tab" aria-selected={filter === t.key} className={filter === t.key ? 'tab active' : 'tab'} onClick={() => setFilter(t.key)}>
              {t.label}
              <span className="tab-count">{count(t.key)}</span>
            </button>
          ))}
        </div>
        <label className="search">
          <Icon name="search" size={18} />
          <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Search by name, email or ID…" aria-label="Search accounts" />
        </label>
      </section>

      <section className="card">
        {accounts.error ? (
          <ErrorBox message={accounts.error} onRetry={accounts.reload} />
        ) : !accounts.data ? (
          <Spinner label="Loading accounts…" />
        ) : shown.length === 0 ? (
          <EmptyState icon="users" title="No accounts found" text="Try a different search or filter." />
        ) : (
          <ul className="acc-list">
            {shown.map((a) => (
              <li key={a.id} className="acc-row">
                <Avatar name={a.displayName} size={44} />
                <div className="acc-main">
                  <strong>
                    {a.displayName}
                    {a.id === me.id && <em> (you)</em>}
                  </strong>
                  <small>{a.email}</small>
                </div>
                <div className="acc-chips">
                  <Chip tone={a.role === 'user' ? 'neutral' : 'primary'}>{ROLE_LABEL[a.role]}</Chip>
                  {a.department && <Chip>{DEPARTMENT_LABEL[a.department]}</Chip>}
                </div>
                <div className="acc-actions">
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
          title={details.displayName}
          subtitle={<Chip tone="primary">{ROLE_LABEL[details.role]}</Chip>}
          onClose={() => setDetails(null)}
          footer={
            <>
              <button type="button" className="btn btn-secondary" onClick={() => setDetails(null)}>
                Close
              </button>
              <span className="spacer" />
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
            {details.department && (
              <div>
                <dt>Department</dt>
                <dd>{DEPARTMENT_LABEL[details.department]}</dd>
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
          }}
        />
      )}
    </div>
  )
}
