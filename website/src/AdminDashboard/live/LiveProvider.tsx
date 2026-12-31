// LiveProvider: the single place that listens to the database in real time.
// It powers: pop-up toasts, the notification bell, unread chat badges and
// automatic refresh of report lists.
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import type { ReactNode } from 'react'
import { accountService, chatService, reportService } from '../../Database'
import type { ChatChannel, Profile, ReportStatus } from '../../Database'
import { STATUS_LABEL, truncate } from '../format'
import { LiveContext } from './live'
import type { AppNotification, ChatEvent, LiveState, ToastItem, ToastKind } from './live'

const MAX_NOTIFICATIONS = 30
const BASE_TITLE = 'Campus Safety Admin'

function nextId(): string {
  return `${Date.now()}-${Math.random().toString(36).slice(2, 8)}`
}

function desktopAlert(title: string, body: string) {
  try {
    if (typeof Notification !== 'undefined' && Notification.permission === 'granted' && document.hidden) {
      new Notification(title, { body })
    }
  } catch {
    // some browsers block this; ignore
  }
}

export default function LiveProvider({ profile, children }: { profile: Profile; children: ReactNode }) {
  const [notifications, setNotifications] = useState<AppNotification[]>([])
  const [toasts, setToasts] = useState<ToastItem[]>([])
  const [channels, setChannels] = useState<ChatChannel[]>([])
  const [channelUnread, setChannelUnread] = useState<Record<string, number>>({})
  const [reportsVersion, setReportsVersion] = useState(0)
  const [pendingAdminCount, setPendingAdminCount] = useState(0)
  const [accountsVersion, setAccountsVersion] = useState(0)
  const [activeChannelId, setActiveChannelId] = useState<string | null>(null)
  const [desktopAlerts, setDesktopAlerts] = useState<NotificationPermission | 'unsupported'>(() =>
    typeof Notification === 'undefined' ? 'unsupported' : Notification.permission,
  )

  // Refs let the long-living realtime callbacks read the newest values.
  const profileIdRef = useRef(profile.id)
  const activeRef = useRef<string | null>(null)
  const ownReportsRef = useRef(new Map<string, number>())
  const listenersRef = useRef(new Set<(event: ChatEvent) => void>())
  const subsRef = useRef(new Map<string, () => void>())

  useEffect(() => {
    profileIdRef.current = profile.id
    activeRef.current = activeChannelId
  }, [profile.id, activeChannelId])

  // ---- toasts & notifications ------------------------------------------------
  const showToast = useCallback((kind: ToastKind, title: string, body?: string, link?: string) => {
    setToasts((list) => [...list.slice(-3), { id: nextId(), kind, title, body, link }])
  }, [])

  const dismissToast = useCallback((id: string) => {
    setToasts((list) => list.filter((t) => t.id !== id))
  }, [])

  const pushNotification = useCallback(
    (n: Pick<AppNotification, 'kind' | 'title' | 'body' | 'link'>) => {
      setNotifications((list) =>
        [{ ...n, id: nextId(), createdAt: new Date().toISOString(), read: false }, ...list].slice(
          0,
          MAX_NOTIFICATIONS,
        ),
      )
      showToast(n.kind, n.title, n.body, n.link)
      desktopAlert(n.title, n.body)
    },
    [showToast],
  )

  const markAllRead = useCallback(() => {
    setNotifications((list) => list.map((n) => ({ ...n, read: true })))
  }, [])

  const markRead = useCallback((id: string) => {
    setNotifications((list) => list.map((n) => (n.id === id ? { ...n, read: true } : n)))
  }, [])

  const enableDesktopAlerts = useCallback(async () => {
    if (typeof Notification === 'undefined') return
    try {
      setDesktopAlerts(await Notification.requestPermission())
    } catch {
      setDesktopAlerts('denied')
    }
  }, [])

  // ---- chat channels ---------------------------------------------------------
  const reloadChannels = useCallback(async () => {
    const [community, students, staff] = await Promise.allSettled([
      chatService.getCommunityChannel(),
      chatService.getDepartmentStudentChats(),
      chatService.getAdminSuperAdminChannels(),
    ])
    const list: ChatChannel[] = []
    if (community.status === 'fulfilled') list.push(community.value)
    if (staff.status === 'fulfilled') list.push(...staff.value)
    if (students.status === 'fulfilled') list.push(...students.value)
    setChannels(list)
  }, [])

  useEffect(() => {
    const first = setTimeout(() => void reloadChannels(), 0)
    const timer = setInterval(() => void reloadChannels(), 60_000)
    return () => {
      clearTimeout(first)
      clearInterval(timer)
    }
  }, [reloadChannels])

  const setActiveChannel = useCallback((channelId: string | null) => {
    setActiveChannelId(channelId)
    if (channelId) {
      setChannelUnread((prev) => {
        if (!prev[channelId]) return prev
        const next = { ...prev }
        delete next[channelId]
        return next
      })
    }
  }, [])

  const subscribeMessages = useCallback((listener: (event: ChatEvent) => void) => {
    listenersRef.current.add(listener)
    return () => {
      listenersRef.current.delete(listener)
    }
  }, [])

  const markOwnReportAction = useCallback((reportId: string) => {
    ownReportsRef.current.set(reportId, Date.now())
  }, [])

  // ---- pending admins (Super Admin only) -------------------------------------
  const isSuperAdmin = profile.role === 'super_admin'
  const initialPendingAlertedRef = useRef(false)

  const refreshPendingAdmins = useCallback(async () => {
    if (!isSuperAdmin) return
    try {
      const list = await accountService.listAllAccounts()
      const pending = list.filter((a) => a.role === 'admin' && !a.department)
      setPendingAdminCount(pending.length)
      if (pending.length > 0 && !initialPendingAlertedRef.current) {
        initialPendingAlertedRef.current = true
        setNotifications((prev) =>
          [
            {
              id: nextId(),
              kind: 'status' as const,
              title: `${pending.length} unassigned admin${pending.length === 1 ? '' : 's'} waiting`,
              body: 'Open Accounts to assign a department so they can access the portal.',
              createdAt: new Date().toISOString(),
              read: false,
              link: 'accounts',
            },
            ...prev,
          ].slice(0, MAX_NOTIFICATIONS),
        )
      }
    } catch {
      // non-fatal; AccountsPage will show any error directly
    }
  }, [isSuperAdmin])

  useEffect(() => {
    if (!isSuperAdmin) return
    let unsubscribe: (() => void) | undefined
    const timer = setTimeout(() => {
      void refreshPendingAdmins()
      unsubscribe = accountService.subscribeToProfiles((event) => {
        setAccountsVersion((v) => v + 1)
        if (event.eventType === 'INSERT' && event.profile?.role === 'admin' && !event.profile.department) {
          pushNotification({
            kind: 'status',
            title: 'New admin awaiting department',
            body: `${event.profile.displayName} (${event.profile.email}) signed up — assign a department in Accounts.`,
            link: 'accounts',
          })
        }
        void refreshPendingAdmins()
      })
    }, 0)
    return () => {
      clearTimeout(timer)
      unsubscribe?.()
    }
  }, [isSuperAdmin, pushNotification, refreshPendingAdmins])

  // ---- realtime: reports -----------------------------------------------------
  useEffect(() => {
    let unsubscribe: (() => void) | undefined
    // The timeout avoids a double-subscribe in React StrictMode (development only).
    const timer = setTimeout(() => {
      unsubscribe = reportService.subscribeToReports((payload) => {
        setReportsVersion((v) => v + 1)
        const row = payload.new as Record<string, unknown> | undefined
        if (!row || !row.id) return
        const id = String(row.id)
        const code = String(row.report_code ?? '')
        const title = String(row.title ?? 'Report')

        if (payload.eventType === 'INSERT') {
          pushNotification({
            kind: 'report',
            title: `New report ${code}`,
            body: title,
            link: `reports?open=${id}`,
          })
        } else if (payload.eventType === 'UPDATE') {
          const own = ownReportsRef.current.get(id)
          if (own && Date.now() - own < 6000) return // I did this myself
          const status = row.status as ReportStatus
          pushNotification({
            kind: 'status',
            title: `Report ${code} is now ${STATUS_LABEL[status] ?? status}`,
            body: title,
            link: `reports?open=${id}`,
          })
        }
      })
    }, 0)
    return () => {
      clearTimeout(timer)
      unsubscribe?.()
    }
  }, [pushNotification])

  // ---- realtime: chat messages (one subscription per channel) ----------------
  useEffect(() => {
    const wanted = new Set(channels.map((c) => c.id))
    const subs = subsRef.current
    const timer = setTimeout(() => {
      for (const id of wanted) {
        if (subs.has(id)) continue
        subs.set(
          id,
          chatService.subscribeToChannelMessages(id, {
            onInsert: (message) => {
              listenersRef.current.forEach((l) => l({ type: 'insert', message }))
              if (message.senderId && message.senderId === profileIdRef.current) return
              const viewing =
                activeRef.current === message.channelId && document.visibilityState === 'visible'
              if (viewing) return
              setChannelUnread((prev) => ({
                ...prev,
                [message.channelId]: (prev[message.channelId] ?? 0) + 1,
              }))
              pushNotification({
                kind: 'message',
                title: `${message.senderAlias} sent a message`,
                body: truncate(message.body, 90),
                link: `chat?channel=${message.channelId}`,
              })
            },
            onDelete: (messageId) => {
              listenersRef.current.forEach((l) => l({ type: 'delete', messageId }))
            },
          }),
        )
      }
      for (const [id, unsubscribe] of subs) {
        if (!wanted.has(id)) {
          unsubscribe()
          subs.delete(id)
        }
      }
    }, 0)
    return () => clearTimeout(timer)
  }, [channels, pushNotification])

  useEffect(() => {
    const subs = subsRef.current
    return () => {
      for (const unsubscribe of subs.values()) unsubscribe()
      subs.clear()
    }
  }, [])

  // ---- browser tab title shows unread count ----------------------------------
  const unreadCount = useMemo(() => notifications.filter((n) => !n.read).length, [notifications])
  useEffect(() => {
    document.title = unreadCount > 0 ? `(${unreadCount}) ${BASE_TITLE}` : BASE_TITLE
  }, [unreadCount])

  const value = useMemo<LiveState>(
    () => ({
      notifications,
      unreadCount,
      toasts,
      showToast: (kind, title, body) => showToast(kind, title, body),
      dismissToast,
      markAllRead,
      markRead,
      desktopAlerts,
      enableDesktopAlerts,
      reportsVersion,
      markOwnReportAction,
      channels,
      reloadChannels,
      channelUnread,
      setActiveChannel,
      subscribeMessages,
      pendingAdminCount,
      accountsVersion,
      refreshPendingAdmins,
    }),
    [
      notifications,
      unreadCount,
      toasts,
      showToast,
      dismissToast,
      markAllRead,
      markRead,
      desktopAlerts,
      enableDesktopAlerts,
      reportsVersion,
      markOwnReportAction,
      channels,
      reloadChannels,
      channelUnread,
      setActiveChannel,
      subscribeMessages,
      pendingAdminCount,
      accountsVersion,
      refreshPendingAdmins,
    ],
  )

  return <LiveContext.Provider value={value}>{children}</LiveContext.Provider>
}
