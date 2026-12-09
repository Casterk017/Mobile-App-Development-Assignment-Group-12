// Popup with the full report.
//  - regular admin: can add a note and mark in progress / resolved / rejected
//  - super admin:   can only read it and delete it
import { useState } from 'react'
import { reportService } from '../../Database'
import type { ReportStatus } from '../../Database'
import { deleteReport } from '../api'
import { useProfile } from '../auth/auth'
import { ConfirmDialog, Modal } from '../components/Modal'
import { Chip, CopyButton, ErrorBox, Spinner, StatusBadge } from '../components/Ui'
import { STATUS_LABEL, errorMessage, formatDateTime } from '../format'
import { useAsync } from '../hooks/useAsync'
import { personLabel, usePeople } from '../hooks/usePeople'
import { useLive } from '../live/live'

export default function ReportDetailsDialog({
  reportId,
  categoryLabel,
  onClose,
  onChanged,
}: {
  reportId: string
  categoryLabel: (key: string) => string
  onClose: () => void
  onChanged: () => void
}) {
  const profile = useProfile()
  const live = useLive()
  const isSuper = profile.role === 'super_admin'

  const detail = useAsync(() => reportService.getReportDetails(reportId), [reportId])
  const report = detail.data
  const people = usePeople([report?.reporterId, report?.resolvedBy, ...(report?.updates ?? []).map((u) => u.actorId)])

  const [note, setNote] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [confirmDelete, setConfirmDelete] = useState(false)

  const closed = report?.status === 'resolved' || report?.status === 'rejected'

  const change = async (next: ReportStatus) => {
    if (!report) return
    if (!note.trim()) return setError('Please write a short note first. It is saved in the report timeline.')
    setBusy(true)
    setError(null)
    try {
      live.markOwnReportAction(report.id)
      await reportService.updateReportStatus(report.id, next, note)
      live.showToast('success', `Report ${report.reportCode} marked ${STATUS_LABEL[next].toLowerCase()}`)
      setNote('')
      detail.reload()
      onChanged()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  const footer = (
    <>
      <button type="button" className="btn btn-secondary" onClick={onClose}>
        Close
      </button>
      <span className="spacer" />
      {report && isSuper && (
        <button type="button" className="btn btn-danger" onClick={() => setConfirmDelete(true)}>
          Delete report
        </button>
      )}
      {report && !isSuper && !closed && (
        <>
          <button type="button" className="btn btn-danger-ghost" onClick={() => void change('rejected')} disabled={busy}>
            Reject
          </button>
          {report.status === 'pending' && (
            <button type="button" className="btn btn-secondary" onClick={() => void change('in_progress')} disabled={busy}>
              Start progress
            </button>
          )}
          <button type="button" className="btn btn-primary" onClick={() => void change('resolved')} disabled={busy}>
            Mark resolved
          </button>
        </>
      )}
    </>
  )

  return (
    <>
      <Modal
        title={report ? report.title : 'Report details'}
        subtitle={report && <StatusBadge status={report.status} />}
        onClose={onClose}
        width={680}
        footer={footer}
      >
        {detail.error ? (
          <ErrorBox message={detail.error} onRetry={detail.reload} />
        ) : !detail.data && detail.loading ? (
          <Spinner />
        ) : !report ? (
          <ErrorBox message="This report no longer exists." />
        ) : (
          <>
            <dl className="facts">
              <div>
                <dt>Report ID</dt>
                <dd>
                  {report.reportCode} <CopyButton value={report.reportCode} label="Copy report ID" />
                </dd>
              </div>
              <div>
                <dt>Type</dt>
                <dd>
                  <Chip>{categoryLabel(report.categoryKey)}</Chip>
                </dd>
              </div>
              <div>
                <dt>Time reported</dt>
                <dd>{formatDateTime(report.createdAt)}</dd>
              </div>
              <div>
                <dt>Location</dt>
                <dd>
                  {report.location} {report.isGpsVerified && <Chip tone="primary">GPS verified</Chip>}
                </dd>
              </div>
              <div>
                <dt>Reporter</dt>
                <dd>{personLabel(people, report.reporterId, 'Student')}</dd>
              </div>
              <div>
                <dt>Reporter ID</dt>
                <dd>
                  <code>{report.reporterId ?? 'deleted account'}</code>
                  {report.reporterId && <CopyButton value={report.reporterId} label="Copy reporter ID" />}
                </dd>
              </div>
              {report.resolvedBy && (
                <div>
                  <dt>Resolved by</dt>
                  <dd>
                    {personLabel(people, report.resolvedBy, 'Admin')}
                    {report.resolvedAt && ` · ${formatDateTime(report.resolvedAt)}`}
                  </dd>
                </div>
              )}
            </dl>

            <h4>Description</h4>
            <p className="description">{report.description}</p>

            <h4>Images</h4>
            {report.signedAttachmentUrls && report.signedAttachmentUrls.length > 0 ? (
              <div className="thumbs">
                {report.signedAttachmentUrls.map((url, i) => (
                  <a key={url} href={url} target="_blank" rel="noreferrer">
                    <img src={url} alt={`Report attachment ${i + 1}`} loading="lazy" />
                  </a>
                ))}
              </div>
            ) : (
              <p className="muted">No images were attached.</p>
            )}

            <h4>Timeline</h4>
            <ol className="timeline">
              {(report.updates ?? []).map((u) => (
                <li key={u.id}>
                  <span className={`timeline-dot st-${u.status}`} />
                  <div>
                    <strong>{STATUS_LABEL[u.status]}</strong>
                    <small>
                      {' '}
                      · {personLabel(people, u.actorId, 'User')} · {formatDateTime(u.createdAt)}
                    </small>
                    {u.note && <p>{u.note}</p>}
                  </div>
                </li>
              ))}
            </ol>

            {!isSuper && !closed && (
              <label className="field">
                <span>Note for the timeline (required to change the status)</span>
                <textarea
                  rows={3}
                  value={note}
                  onChange={(e) => setNote(e.target.value)}
                  placeholder="e.g. Technician sent. Expected fix by 5 PM."
                  maxLength={500}
                />
              </label>
            )}
            {!isSuper && closed && <p className="muted">This report is closed, so it can no longer be changed.</p>}
            {isSuper && <p className="muted">Super Admins can read and delete reports. Department admins resolve them.</p>}

            {error && (
              <p className="form-error" role="alert">
                {error}
              </p>
            )}
          </>
        )}
      </Modal>

      {confirmDelete && report && (
        <ConfirmDialog
          title="Delete this report?"
          danger
          confirmLabel="Delete report"
          message={
            <>
              <p>
                <strong>
                  {report.reportCode} · {report.title}
                </strong>{' '}
                will be permanently removed, including its timeline. This cannot be undone.
              </p>
            </>
          }
          onCancel={() => setConfirmDelete(false)}
          onConfirm={async () => {
            await deleteReport(report.id)
            live.showToast('success', `Report ${report.reportCode} deleted`)
            onChanged()
            onClose()
          }}
        />
      )}
    </>
  )
}
