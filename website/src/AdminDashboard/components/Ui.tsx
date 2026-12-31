// Small reusable pieces: avatar, spinner, badges, empty/error boxes, copy button.
import { useState } from 'react'
import type { ReactNode } from 'react'
import type { ReportStatus } from '../../Database'
import { STATUS_LABEL, initials } from '../format'
import Icon from './Icons'
import type { IconName } from './Icons'

export function Avatar({
  name,
  src,
  size = 40,
}: {
  name: string
  src?: string | null
  size?: number
}) {
  const [failedSrc, setFailedSrc] = useState<string | null>(null)
  const showImage = Boolean(src && src !== failedSrc)

  // Same name always gets the same colour.
  let hash = 0
  for (const ch of name) hash = (hash * 31 + ch.charCodeAt(0)) % 360
  return (
    <span
      className="avatar"
      style={{
        width: size,
        height: size,
        fontSize: size * 0.38,
        background: `hsl(${(hash % 60) + 130} 45% var(--avatar-l))`,
      }}
      aria-hidden="true"
    >
      {showImage ? (
        <img
          src={src!}
          alt=""
          className="avatar-img"
          onError={() => setFailedSrc(src ?? null)}
        />
      ) : (
        initials(name)
      )}
    </span>
  )
}

export function Spinner({ label = 'Loading…' }: { label?: string }) {
  return (
    <div className="spinner-wrap" role="status">
      <span className="spinner" />
      <span>{label}</span>
    </div>
  )
}

export function StatusBadge({ status }: { status: ReportStatus }) {
  return <span className={`badge st-${status}`}>{STATUS_LABEL[status]}</span>
}

export function Chip({
  tone = 'neutral',
  children,
}: {
  tone?: 'neutral' | 'primary' | 'warn' | 'danger'
  children: ReactNode
}) {
  return <span className={`chip chip-${tone}`}>{children}</span>
}

export function EmptyState({
  icon,
  title,
  text,
  action,
}: {
  icon: IconName
  title: string
  text?: string
  action?: ReactNode
}) {
  return (
    <div className="empty">
      <span className="empty-icon">
        <Icon name={icon} size={26} />
      </span>
      <h3>{title}</h3>
      {text && <p>{text}</p>}
      {action}
    </div>
  )
}

export function ErrorBox({ message, onRetry }: { message: string; onRetry?: () => void }) {
  return (
    <div className="error-box" role="alert">
      <Icon name="alert" size={18} />
      <span>{message}</span>
      {onRetry && (
        <button type="button" className="btn btn-sm btn-secondary" onClick={onRetry}>
          Try again
        </button>
      )}
    </div>
  )
}

export function CopyButton({ value, label = 'Copy' }: { value: string; label?: string }) {
  const [copied, setCopied] = useState(false)
  const copy = () => {
    void navigator.clipboard
      ?.writeText(value)
      .then(() => {
        setCopied(true)
        setTimeout(() => setCopied(false), 1500)
      })
      .catch(() => undefined)
  }
  return (
    <button type="button" className="icon-btn" onClick={copy} title={copied ? 'Copied!' : label} aria-label={label}>
      <Icon name={copied ? 'check' : 'copy'} size={16} />
    </button>
  )
}

export function StatCard({
  label,
  value,
  hint,
  icon,
  tone = 'primary',
}: {
  label: string
  value: ReactNode
  hint?: string
  icon: IconName
  tone?: 'primary' | 'warn' | 'info' | 'danger'
}) {
  return (
    <div className="card stat">
      <span className={`stat-icon tone-${tone}`}>
        <Icon name={icon} size={20} />
      </span>
      <div>
        <p className="label">{label}</p>
        <p className="stat-value">{value}</p>
        {hint && <p className="stat-hint">{hint}</p>}
      </div>
    </div>
  )
}
