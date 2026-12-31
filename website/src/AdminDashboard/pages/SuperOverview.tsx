// Overview for the Super Admin: system-wide analytics, system config modal, + both rankings.
import { useState } from 'react'
import { Link } from 'react-router-dom'
import { categoryService, departmentService, leaderboardService, reportService } from '../../Database'
import type { AdminDepartment, RankingPeriod } from '../../Database'
import { useProfile } from '../auth/auth'
import { BarList, DonutChart } from '../components/Charts'
import Icon from '../components/Icons'
import RankingCard, { PeriodToggle } from '../components/RankingCard'
import { ErrorBox, Spinner, StatCard } from '../components/Ui'
import { formatDepartmentLabel } from '../format'
import { useAsync } from '../hooks/useAsync'
import { useLive } from '../live/live'
import SystemConfigModal from './SystemConfigModal'

export default function SuperOverview() {
  const profile = useProfile()
  const live = useLive()
  const v = live.reportsVersion
  const [period, setPeriod] = useState<RankingPeriod>('monthly')
  const [configOpen, setConfigOpen] = useState(false)
  const [configVersion, setConfigVersion] = useState(0)

  const stats = useAsync(() => reportService.getDashboardStats(), [v])
  const cats = useAsync(() => categoryService.getAllCategoryMappings(), [configVersion])
  const depts = useAsync(() => departmentService.getAllDepartments(), [configVersion])
  const catKey = (cats.data ?? []).map((c) => `${c.categoryKey}:${c.department}:${c.displayLabel}`).join(',')

  // Exact counts per category (total + resolved), then grouped by department.
  const perCategory = useAsync(async () => {
    const list = cats.data ?? []
    return Promise.all(
      list.map(async (c) => {
        const [all, done] = await Promise.all([
          reportService.getReports({ categoryKey: c.categoryKey, limit: 1 }),
          reportService.getReports({ categoryKey: c.categoryKey, status: 'resolved', limit: 1 }),
        ])
        return { category: c, total: all.totalCount, resolved: done.totalCount }
      }),
    )
  }, [catKey, v])

  const admins = useAsync(() => leaderboardService.getAdminRankings(period, 10), [period, v])
  const students = useAsync(() => leaderboardService.getUserRankings(period, 10), [period, v])

  const s = stats.data
  const rate = s && s.totalCount > 0 ? Math.round((s.resolvedCount / s.totalCount) * 100) : 0

  const byDept = new Map<AdminDepartment, { total: number; resolved: number }>()
  for (const row of perCategory.data ?? []) {
    const cur = byDept.get(row.category.department) ?? { total: 0, resolved: 0 }
    cur.total += row.total
    cur.resolved += row.resolved
    byDept.set(row.category.department, cur)
  }
  const deptItems = [...byDept.entries()]
    .sort((a, b) => b[1].total - a[1].total)
    .map(([dept, n]) => ({
      label: `${formatDepartmentLabel(dept, depts.data)} admin`,
      value: n.total,
      secondary: n.resolved,
    }))

  const catItems = [...(perCategory.data ?? [])]
    .sort((a, b) => b.total - a.total)
    .map((row) => ({
      label: row.category.displayLabel,
      value: row.total,
      note: formatDepartmentLabel(row.category.department, depts.data),
    }))

  return (
    <div className="stack">
      <section className="hero">
        <div>
          <p className="hero-eyebrow">SYSTEM-WIDE</p>
          <h2>Campus overview</h2>
          <p>
            {s
              ? `${s.totalCount} reports in total · ${rate}% resolved · ${s.waitingCount} waiting across all departments.`
              : 'Loading the latest numbers…'}
          </p>
        </div>
        <div className="hero-actions">
          <button type="button" className="btn btn-light" onClick={() => setConfigOpen(true)}>
            <Icon name="sliders" size={16} /> Categories &amp; departments
          </button>
          <PeriodToggle value={period} onChange={setPeriod} />
        </div>
      </section>

      {live.pendingAdminCount > 0 && (
        <section className="pending-banner" role="status">
          <span className="pending-banner-icon">
            <Icon name="alert" size={20} />
          </span>
          <div className="pending-banner-text">
            <strong>
              {live.pendingAdminCount} new admin {live.pendingAdminCount === 1 ? 'account is' : 'accounts are'} awaiting department assignment
            </strong>
            <span>Assign a department in Accounts so they can sign in to their dashboard.</span>
          </div>
          <Link to="/superadmin/accounts" className="btn btn-primary btn-sm">
            Review in Accounts
          </Link>
        </section>
      )}

      {stats.error && <ErrorBox message={stats.error} onRetry={stats.reload} />}

      <div className="grid-4">
        <StatCard label="Total reports" value={s?.totalCount ?? '–'} hint="All departments" icon="reports" />
        <StatCard label="Waiting to be resolved" value={s?.waitingCount ?? '–'} hint="Pending + in progress" icon="clock" tone="warn" />
        <StatCard label="Resolved" value={s?.resolvedCount ?? '–'} hint={`${rate}% resolution rate`} icon="check" />
        <StatCard label="Rejected" value={s?.rejectedCount ?? '–'} hint="Closed without action" icon="alert" tone="danger" />
      </div>

      <div className="grid-2">
        <section className="card">
          <header className="card-head">
            <div>
              <h3>Report status</h3>
              <p className="muted">Where every report stands</p>
            </div>
          </header>
          {s ? (
            <DonutChart
              centerLabel="reports"
              segments={[
                { label: 'Pending', value: s.pendingCount, color: 'var(--st-pending-dot)' },
                { label: 'In progress', value: s.inProgressCount, color: 'var(--st-in_progress-dot)' },
                { label: 'Resolved', value: s.resolvedCount, color: 'var(--st-resolved-dot)' },
                { label: 'Rejected', value: s.rejectedCount, color: 'var(--st-rejected-dot)' },
              ]}
            />
          ) : (
            <Spinner />
          )}
        </section>

        <section className="card">
          <header className="card-head">
            <div>
              <h3>Admin workload</h3>
              <p className="muted">Reports assigned to each admin and how many are resolved</p>
            </div>
          </header>
          {perCategory.error ? (
            <ErrorBox message={perCategory.error} onRetry={perCategory.reload} />
          ) : !perCategory.data ? (
            <Spinner />
          ) : (
            <BarList items={deptItems} primaryName="Assigned" secondaryName="Resolved" />
          )}
        </section>
      </div>

      <section className="card">
        <header className="card-head">
          <div>
            <h3>Reports by category</h3>
            <p className="muted">What people report most</p>
          </div>
          <button type="button" className="btn btn-secondary btn-sm" onClick={() => setConfigOpen(true)}>
            <Icon name="sliders" size={15} /> Manage
          </button>
        </header>
        {!perCategory.data ? <Spinner /> : <BarList items={catItems} primaryName="Reports" />}
      </section>

      <div className="grid-2">
        <RankingCard
          title="Admin ranking"
          subtitle="By number of reports resolved"
          metricLabel="resolved"
          entries={admins.data}
          loading={admins.loading}
          error={admins.error}
          meId={profile.id}
        />
        <RankingCard
          title="Student ranking"
          subtitle="By number of their submitted reports that were resolved"
          metricLabel="resolved"
          entries={students.data}
          loading={students.loading}
          error={students.error}
        />
      </div>

      {configOpen && (
        <SystemConfigModal
          onClose={() => setConfigOpen(false)}
          onChanged={() => setConfigVersion((n) => n + 1)}
        />
      )}
    </div>
  )
}
