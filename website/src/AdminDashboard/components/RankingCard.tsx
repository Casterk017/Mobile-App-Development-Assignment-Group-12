import type { ReactNode } from 'react'
import type { LeaderboardEntry, RankingPeriod } from '../../Database'
import { formatDepartmentLabel } from '../format'
import { Avatar, EmptyState, ErrorBox, Spinner } from './Ui'

export function PeriodToggle({
  value,
  onChange,
}: {
  value: RankingPeriod
  onChange: (p: RankingPeriod) => void
}) {
  return (
    <div className="seg" role="group" aria-label="Ranking period">
      <button type="button" className={value === 'monthly' ? 'seg-btn active' : 'seg-btn'} onClick={() => onChange('monthly')}>
        This month
      </button>
      <button type="button" className={value === 'all_time' ? 'seg-btn active' : 'seg-btn'} onClick={() => onChange('all_time')}>
        All time
      </button>
    </div>
  )
}

export default function RankingCard({
  title,
  subtitle,
  metricLabel,
  entries,
  loading,
  error,
  meId,
  footer,
  action,
}: {
  title: string
  subtitle: string
  /** what the big number means, e.g. "resolved" */
  metricLabel: string
  entries: LeaderboardEntry[] | null
  loading: boolean
  error: string | null
  meId?: string
  footer?: ReactNode
  action?: ReactNode
}) {
  return (
    <section className="card">
      <header className="card-head">
        <div>
          <h3>{title}</h3>
          <p className="muted">{subtitle}</p>
        </div>
        {action}
      </header>

      {error ? (
        <ErrorBox message={error} />
      ) : !entries && loading ? (
        <Spinner />
      ) : entries && entries.length === 0 ? (
        <EmptyState icon="trophy" title="No rankings yet" text="Rankings appear after the first report is resolved." />
      ) : (
        <ol className="rank-list">
          {(entries ?? []).map((e) => (
            <li key={e.profileId} className={e.profileId === meId ? 'rank-row me' : 'rank-row'}>
              <span className={`rank-num rank-${Math.min(e.rank, 4)}`}>{e.rank}</span>
              <Avatar name={e.publicAlias} src={e.avatarUrl} size={36} />
              <span className="rank-name">
                <strong>
                  {e.publicAlias}
                  {e.profileId === meId && <em> (you)</em>}
                </strong>
                {e.department && <small>{formatDepartmentLabel(e.department)}</small>}
              </span>
              <span className="rank-score">
                <strong>{e.verifiedContributions}</strong>
                <small>{metricLabel}</small>
              </span>
              <span className="rank-points">{e.points} pts</span>
            </li>
          ))}
        </ol>
      )}
      {footer}
    </section>
  )
}
