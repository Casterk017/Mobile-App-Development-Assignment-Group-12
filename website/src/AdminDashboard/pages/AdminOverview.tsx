// Overview for a regular (department) admin: analytics + ranking.
import { useState } from 'react'
import { Link } from 'react-router-dom'
import { leaderboardService, reportService } from '../../Database'
import type { LeaderboardEntry, RankingPeriod } from '../../Database'
import { useProfile } from '../auth/auth'
import { StackedBar } from '../components/Charts'
import RankingCard, { PeriodToggle } from '../components/RankingCard'
import { EmptyState, ErrorBox, Spinner, StatCard } from '../components/Ui'
import { formatDepartmentLabel, timeAgo } from '../format'
import { useAsync } from '../hooks/useAsync'
import { useLive } from '../live/live'

function greeting(): string {
  const h = new Date().getHours()
  return h < 12 ? 'Good morning' : h < 18 ? 'Good afternoon' : 'Good evening'
}

export default function AdminOverview() {
  const profile = useProfile()
  const live = useLive()
  const [period, setPeriod] = useState<RankingPeriod>('monthly')
  const v = live.reportsVersion

  const stats = useAsync(() => reportService.getDashboardStats(), [v])
  const waiting = useAsync(() => reportService.getReports({ status: 'pending', limit: 5 }), [v])
  const ranking = useAsync(async () => {
    try {
      return { entries: await leaderboardService.getAdminRankings(period, 10), restricted: false }
    } catch {
      return { entries: [] as LeaderboardEntry[], restricted: true }
    }
  }, [period, v])
  const mine = useAsync(() => leaderboardService.getMyRank(period), [period, v])

  const s = stats.data
  const dept = profile.department ? formatDepartmentLabel(profile.department) : 'Admin'

  return (
    <div className="stack">
      <section className="hero">
        <div>
          <p className="hero-eyebrow">{dept.toUpperCase()} DEPARTMENT</p>
          <h2>
            {greeting()}, {profile.displayName.split(' ')[0]}
          </h2>
          <p>
            {s
              ? s.waitingCount === 0
                ? 'Nothing is waiting for you right now. Nice work!'
                : `You have ${s.waitingCount} report${s.waitingCount === 1 ? '' : 's'} waiting to be resolved.`
              : 'Loading your numbers…'}
          </p>
        </div>
        <Link className="btn btn-light" to="/admin/reports">
          Open reports
        </Link>
      </section>

      {stats.error && <ErrorBox message={stats.error} onRetry={stats.reload} />}

      <div className="grid-4">
        <StatCard label="Reports received" value={s?.totalCount ?? '–'} hint={`${dept} department`} icon="reports" />
        <StatCard label="Waiting to be resolved" value={s?.waitingCount ?? '–'} hint="Pending + in progress" icon="clock" tone="warn" />
        <StatCard label="Resolved" value={s?.resolvedCount ?? '–'} hint="Fixed and closed" icon="check" />
        <StatCard label="Rejected" value={s?.rejectedCount ?? '–'} hint="Closed without action" icon="alert" tone="danger" />
      </div>

      <div className="grid-2">
        <RankingCard
          title="Admin ranking"
          subtitle="Ranked by reports resolved"
          metricLabel="resolved"
          entries={ranking.data?.entries ?? null}
          loading={ranking.loading}
          error={null}
          meId={profile.id}
          action={<PeriodToggle value={period} onChange={setPeriod} />}
          footer={
            ranking.data?.restricted ? (
              <div className="rank-fallback">
                <p className="muted">The team ranking is not available for your account yet.</p>
                <p>
                  {mine.data
                    ? `You are #${mine.data.rank} with ${mine.data.verifiedContributions} resolved (${mine.data.points} pts).`
                    : 'You have no resolved reports in this period yet.'}
                </p>
              </div>
            ) : mine.data && !ranking.data?.entries.some((e) => e.profileId === profile.id) ? (
              <p className="rank-fallback">
                You are #{mine.data.rank} with {mine.data.verifiedContributions} resolved.
              </p>
            ) : null
          }
        />

        <div className="stack">
          <section className="card">
            <header className="card-head">
              <div>
                <h3>Report status</h3>
                <p className="muted">Your department at a glance</p>
              </div>
            </header>
            {s ? (
              <StackedBar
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
                <h3>Waiting for you</h3>
                <p className="muted">Newest pending reports</p>
              </div>
              <Link className="link-btn" to="/admin/reports">
                View all
              </Link>
            </header>
            {waiting.error ? (
              <ErrorBox message={waiting.error} onRetry={waiting.reload} />
            ) : !waiting.data ? (
              <Spinner />
            ) : waiting.data.items.length === 0 ? (
              <EmptyState icon="check" title="All clear" text="No pending reports." />
            ) : (
              <ul className="mini-list">
                {waiting.data.items.map((r) => (
                  <li key={r.id}>
                    <Link to={`/admin/reports?open=${r.id}`}>
                      <span>
                        <strong>{r.title}</strong>
                        <small>
                          {r.reportCode} · {r.location}
                        </small>
                      </span>
                      <small>{timeAgo(r.createdAt)}</small>
                    </Link>
                  </li>
                ))}
              </ul>
            )}
          </section>
        </div>
      </div>
    </div>
  )
}