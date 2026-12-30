import { createContext, useContext } from 'react'
import type { ChatChannel, ChatMessage } from '../../Database'

export type ToastKind = 'success' | 'error' | 'info' | 'report' | 'status' | 'message'

export interface ToastItem {
  id: string
  kind: ToastKind
  title: string
  body?: string
  /** Route after /admin or /superadmin, e.g. "reports" or "chat?channel=ID" */
  link?: string
}

export interface AppNotification {
  id: string
  kind: 'report' | 'status' | 'message'
  title: string
  body: string
  createdAt: string
  read: boolean
  link: string
}

export type ChatEvent =
  | { type: 'insert'; message: ChatMessage }
  | { type: 'delete'; messageId: string }

export interface LiveState {
  // notifications (bell + pop-ups)
  notifications: AppNotification[]
  unreadCount: number
  toasts: ToastItem[]
  showToast: (kind: ToastKind, title: string, body?: string) => void
  dismissToast: (id: string) => void
  markAllRead: () => void
  markRead: (id: string) => void
  desktopAlerts: NotificationPermission | 'unsupported'
  enableDesktopAlerts: () => Promise<void>

  // reports
  /** Goes up by 1 every time any report changes in the database. */
  reportsVersion: number
  /** Call right before you change a report yourself, so you are not notified about your own action. */
  markOwnReportAction: (reportId: string) => void

  // chat
  channels: ChatChannel[]
  reloadChannels: () => Promise<void>
  channelUnread: Record<string, number>
  setActiveChannel: (channelId: string | null) => void
  subscribeMessages: (listener: (event: ChatEvent) => void) => () => void

  // accounts (Super Admin)
  /** Number of regular admins whose department has not been assigned yet. */
  pendingAdminCount: number
  /** Goes up by 1 whenever any profile row changes in real time. */
  accountsVersion: number
  refreshPendingAdmins: () => Promise<void>
}

export const LiveContext = createContext<LiveState | null>(null)

export function useLive(): LiveState {
  const ctx = useContext(LiveContext)
  if (!ctx) throw new Error('useLive must be used inside <LiveProvider>')
  return ctx
}
