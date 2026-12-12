// Pop-up toasts (bottom-right) and the bell menu in the top bar.
import { useEffect, useRef, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useLive } from '../live/live'
import type { ToastItem } from '../live/live'
import { timeAgo } from '../format'
import Icon from './Icons'
import type { IconName } from './Icons'

const KIND_ICON: Record<ToastItem['kind'], IconName> = {
  success: 'check',
  error: 'alert',
  info: 'bell',
  report: 'reports',
  status: 'shield',
  message: 'chat',
}

function Toast({ toast, base }: { toast: ToastItem; base: string }) {
  const { dismissToast } = useLive()
  const navigate = useNavigate()

  useEffect(() => {
    const timer = setTimeout(() => dismissToast(toast.id), toast.kind === 'error' ? 8000 : 6000)
    return () => clearTimeout(timer)
  }, [toast.id, toast.kind, dismissToast])

  const open = () => {
    if (!toast.link) return
    navigate(`${base}/${toast.link}`)
    dismissToast(toast.id)
  }

  return (
    <div className={`toast toast-${toast.kind}`} role="status">
      <span className="toast-icon">
        <Icon name={KIND_ICON[toast.kind]} size={18} />
      </span>
      <button type="button" className="toast-main" onClick={open} disabled={!toast.link}>
        <strong>{toast.title}</strong>
        {toast.body && <span>{toast.body}</span>}
      </button>
      <button type="button" className="icon-btn" onClick={() => dismissToast(toast.id)} aria-label="Dismiss">
        <Icon name="close" size={16} />
      </button>
    </div>
  )
}

export function ToastViewport({ base }: { base: string }) {
  const { toasts } = useLive()
  return (
    <div className="toast-stack" aria-live="polite">
      {toasts.map((t) => (
        <Toast key={t.id} toast={t} base={base} />
      ))}
    </div>
  )
}

export function NotificationBell({ base }: { base: string }) {
  const live = useLive()
  const navigate = useNavigate()
  const [open, setOpen] = useState(false)
  const wrapRef = useRef<HTMLDivElement>(null)

  useEffect(() => {
    if (!open) return
    const onClick = (e: MouseEvent) => {
      if (wrapRef.current && !wrapRef.current.contains(e.target as Node)) setOpen(false)
    }
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setOpen(false)
    }
    document.addEventListener('mousedown', onClick)
    document.addEventListener('keydown', onKey)
    return () => {
      document.removeEventListener('mousedown', onClick)
      document.removeEventListener('keydown', onKey)
    }
  }, [open])

  return (
    <div className="bell-wrap" ref={wrapRef}>
      <button
        type="button"
        className="icon-btn icon-btn-lg"
        onClick={() => setOpen((o) => !o)}
        aria-label={`Notifications${live.unreadCount ? `, ${live.unreadCount} unread` : ''}`}
        aria-expanded={open}
      >
        <Icon name="bell" />
        {live.unreadCount > 0 && <span className="bell-badge">{live.unreadCount > 9 ? '9+' : live.unreadCount}</span>}
      </button>

      {open && (
        <div className="bell-menu" role="menu">
          <div className="bell-head">
            <strong>Notifications</strong>
            <button type="button" className="link-btn" onClick={live.markAllRead} disabled={live.unreadCount === 0}>
              Mark all as read
            </button>
          </div>

          <ul className="bell-list">
            {live.notifications.length === 0 && (
              <li className="bell-empty">You are all caught up. New reports and messages show up here.</li>
            )}
            {live.notifications.map((n) => (
              <li key={n.id}>
                <button
                  type="button"
                  className={n.read ? 'bell-item' : 'bell-item unread'}
                  onClick={() => {
                    live.markRead(n.id)
                    setOpen(false)
                    navigate(`${base}/${n.link}`)
                  }}
                >
                  <span className={`toast-icon toast-${n.kind}`}>
                    <Icon name={KIND_ICON[n.kind]} size={16} />
                  </span>
                  <span className="bell-text">
                    <strong>{n.title}</strong>
                    <span>{n.body}</span>
                    <small>{timeAgo(n.createdAt)}</small>
                  </span>
                </button>
              </li>
            ))}
          </ul>

          <div className="bell-foot">
            {live.desktopAlerts === 'default' && (
              <button type="button" className="btn btn-sm btn-secondary" onClick={() => void live.enableDesktopAlerts()}>
                Turn on desktop alerts
              </button>
            )}
            {live.desktopAlerts === 'granted' && <small>Desktop alerts are on (shown when this tab is hidden).</small>}
            {live.desktopAlerts === 'denied' && <small>Desktop alerts are blocked in your browser settings.</small>}
            <small className="bell-note">Email alerts need a backend email service and are planned next.</small>
          </div>
        </div>
      )}
    </div>
  )
}
