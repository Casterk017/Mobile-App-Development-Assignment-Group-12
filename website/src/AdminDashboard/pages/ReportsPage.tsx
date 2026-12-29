import { useState } from 'react'
import { useSearchParams } from 'react-router-dom'
import { categoryService, pinService, reportService } from '../../Database'
import type { ReportStatus } from '../../Database'
import { useProfile } from '../auth/auth'
import Icon from '../components/Icons'
import { Chip, EmptyState, ErrorBox, Spinner, StatusBadge } from '../components/Ui'
import { formatDateTime, timeAgo } from '../format'
import { useAsync } from '../hooks/useAsync'
import { useDebounced } from '../hooks/useDebounced'
import { personLabel, usePeople } from '../hooks/usePeople'
import { useLive } from '../live/live'
import ReportDetailsDialog from './ReportDetailsDialog'

type StatusFilter = ReportStatus | 'all'

export default function ReportsPage() {
  const profile = useProfile()
  const live = useLive()
  const [params, setParams] = useSearchParams()
  const openId = params.get('open')

  const [status, setStatus] = useState<StatusFilter>('all')
  const [categoryKey, setCategoryKey] = useState('')
  const [pinId, setPinId] = useState('')
  const [searchText, setSearchText] = useState('')
  const [pageSize, setPageSize] = useState(10)
  const [page, setPage] = useState(0)

  // PostgREST filters break on these characters, so remove them from the search box.
  const search = useDebounced(searchText.replace(/[,()%*\\]/g, ' ').trim(), 350)
  const v = live.reportsVersion

  const isSuper = profile.role === 'super_admin'
  const categories = useAsync(
    () => (isSuper ? categoryService.getAllCategoryMappings() : categoryService.getActiveCategoryMappings()),
    [isSuper],
  )
  const pins = useAsync(() => pinService.getPresetPins(), [])
  const stats = useAsync(() => reportService.getDashboardStats(), [v])
  const list = useAsync(
    () =>
      reportService.getReports({
        limit: pageSize,
        offset: page * pageSize,
        status: status === 'all' ? undefined : status,
        categoryKey: categoryKey || undefined,
        pinId: pinId || undefined,
        search: search || undefined,
      }),
    [pageSize, page, status, categoryKey, pinId, search, v],
  )

  const people = usePeople(list.data?.items.map((r) => r.reporterId) ?? [])

  const categoryOptions = (categories.data ?? []).filter((c) => isSuper || c.department === profile.department)
  const categoryLabel = (key: string) => categories.data?.find((c) => c.categoryKey === key)?.displayLabel ?? key

  const counts: Record<StatusFilter, number | undefined> = {
    all: stats.data?.totalCount,
    pending: stats.data?.pendingCount,
    in_progress: stats.data?.inProgressCount,
    resolved: stats.data?.resolvedCount,
    rejected: stats.data?.rejectedCount,
  }
  const tabs: { key: StatusFilter; label: string }[] = [
    { key: 'all', label: 'All' },
    { key: 'pending', label: 'Pending' },
    { key: 'in_progress', label: 'In progress' },
    { key: 'resolved', label: 'Resolved' },
    { key: 'rejected', label: 'Rejected' },
  ]

  const filtersActive = status !== 'all' || categoryKey !== '' || pinId !== '' || searchText !== ''
  const clearFilters = () => {
    setStatus('all')
    setCategoryKey('')
    setPinId('')
    setSearchText('')
    setPage(0)
  }

  const total = list.data?.totalCount ?? 0
  const from = total === 0 ? 0 : page * pageSize + 1
  const to = page * pageSize + (list.data?.items.length ?? 0)

  return (
    <div className="stack">
      <section className="card filters">
        <div className="tabs" role="tablist" aria-label="Filter by status">
          {tabs.map((t) => (
            <button
              key={t.key}
              type="button"
              role="tab"
              aria-selected={status === t.key}
              className={status === t.key ? 'tab active' : 'tab'}
              onClick={() => {
                setStatus(t.key)
                setPage(0)
              }}
            >
              {t.label}
              {counts[t.key] !== undefined && <span className="tab-count">{counts[t.key]}</span>}
            </button>
          ))}
        </div>

        <div className="filter-row">
          <label className="search">
            <Icon name="search" size={18} />
            <input
              value={searchText}
              onChange={(e) => {
                setSearchText(e.target.value)
                setPage(0)
              }}
              placeholder="Search by title or report ID…"
              aria-label="Search reports"
            />
          </label>

          <select
            value={categoryKey}
            onChange={(e) => {
              setCategoryKey(e.target.value)
              setPage(0)
            }}
            aria-label="Filter by category"
          >
            <option value="">All categories</option>
            {categoryOptions.map((c) => (
              <option key={c.categoryKey} value={c.categoryKey}>
                {c.displayLabel}
              </option>
            ))}
          </select>

          <select
            value={pinId}
            onChange={(e) => {
              setPinId(e.target.value)
              setPage(0)
            }}
            aria-label="Filter by location"
          >
            <option value="">All locations</option>
            {(pins.data ?? []).map((p) => (
              <option key={p.id} value={p.id}>
                {p.blockName}
              </option>
            ))}
          </select>

          {filtersActive && (
            <button type="button" className="link-btn" onClick={clearFilters}>
              Clear filters
            </button>
          )}
        </div>
      </section>

      <section className="card table-card">
        {list.error ? (
          <ErrorBox message={list.error} onRetry={list.reload} />
        ) : !list.data ? (
          <Spinner label="Loading reports…" />
        ) : list.data.items.length === 0 ? (
          <EmptyState
            icon="reports"
            title="No reports found"
            text={filtersActive ? 'Try removing some filters.' : 'New reports will appear here automatically.'}
            action={
              filtersActive ? (
                <button type="button" className="btn btn-secondary" onClick={clearFilters}>
                  Clear filters
                </button>
              ) : undefined
            }
          />
        ) : (
          <div className={list.loading ? 'table-wrap is-loading' : 'table-wrap'}>
            <table className="table">
              <thead>
                <tr>
                  <th>Report</th>
                  <th>Category</th>
                  <th>Reported by</th>
                  <th>Time reported</th>
                  <th>Status</th>
                  <th />
                </tr>
              </thead>
              <tbody>
                {list.data.items.map((r) => (
                  <tr key={r.id}>
                    <td data-label="Report">
                      <strong className="cell-title">{r.title}</strong>
                      <small className="cell-sub">
                        {r.reportCode} · {r.location}
                      </small>
                    </td>
                    <td data-label="Category">
                      <Chip>{categoryLabel(r.categoryKey)}</Chip>
                    </td>
                    <td data-label="Reported by">{personLabel(people, r.reporterId, 'Student')}</td>
                    <td data-label="Time" title={formatDateTime(r.createdAt)}>
                      {timeAgo(r.createdAt)}
                    </td>
                    <td data-label="Status">
                      <StatusBadge status={r.status} />
                    </td>
                    <td className="cell-action">
                      <button type="button" className="btn btn-secondary btn-sm" onClick={() => setParams({ open: r.id })}>
                        Details
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {list.data && list.data.totalCount > 0 && (
          <footer className="pager">
            <span className="muted">
              Showing {from}–{to} of {total}
            </span>
            <div className="pager-controls">
              <label>
                <span className="muted">Rows</span>
                <select
                  value={pageSize}
                  onChange={(e) => {
                    setPageSize(Number(e.target.value))
                    setPage(0)
                  }}
                >
                  {[10, 25, 50].map((n) => (
                    <option key={n} value={n}>
                      {n}
                    </option>
                  ))}
                </select>
              </label>
              <button type="button" className="icon-btn" onClick={() => setPage((p) => p - 1)} disabled={page === 0} aria-label="Previous page">
                <Icon name="chevronLeft" />
              </button>
              <button type="button" className="icon-btn" onClick={() => setPage((p) => p + 1)} disabled={!list.data.hasMore} aria-label="Next page">
                <Icon name="chevronRight" />
              </button>
            </div>
          </footer>
        )}
      </section>

      {openId && (
        <ReportDetailsDialog
          reportId={openId}
          categoryLabel={categoryLabel}
          onClose={() => setParams({})}
          onChanged={() => {
            list.reload()
            stats.reload()
          }}
        />
      )}
    </div>
  )
}
