// Telegram-style chat: conversation list on the left, messages on the right.
//  1. Pinned: "Campus Safety Circle"  (group chat of all students + staff)
//  2. Staff chats (Admin <-> Super Admin)
//  3. Student chats (personal chats with students)
import { useEffect, useRef, useState } from 'react'
import type { FormEvent, KeyboardEvent } from 'react'
import { useSearchParams } from 'react-router-dom'
import { DEFAULT_ADMIN_DEPARTMENTS, chatService, departmentService } from '../../Database'
import type { AdminDepartment, ChatChannel, ChatMessage, DepartmentRecord, UserRole } from '../../Database'
import { getChannelPeers, listStaff, listStudents, openStudentChat } from '../api'
import type { Person } from '../api'
import { useProfile } from '../auth/auth'
import Icon from '../components/Icons'
import { ConfirmDialog, Modal } from '../components/Modal'
import { Avatar, Chip, EmptyState, ErrorBox, Spinner } from '../components/Ui'
import { ROLE_LABEL, formatDay, formatDepartmentLabel, formatTime, sameDay, shortId, timeAgo, truncate } from '../format'
import { useAsync } from '../hooks/useAsync'
import { personLabel, usePeople } from '../hooks/usePeople'
import { useLive } from '../live/live'

const FALLBACK_DEPARTMENTS: AdminDepartment[] = [...DEFAULT_ADMIN_DEPARTMENTS]

/** Lower-case and drop spaces, dashes and a leading "ID" so "ID F60E-8169" finds "f60e8169...". */
function squash(text: string): string {
  return text.toLowerCase().replace(/^\s*id[\s:#-]*/, '').replace(/[^a-z0-9@.]/g, '')
}

function ChatThread({
  channel,
  title,
  subtitle,
  avatarUrl,
  canDelete,
  onBack,
}: {
  channel: ChatChannel
  title: string
  subtitle: string
  avatarUrl?: string | null
  canDelete: boolean
  onBack: () => void
}) {
  const profile = useProfile()
  const live = useLive()
  const { setActiveChannel, subscribeMessages } = live

  const loaded = useAsync(() => chatService.getMessages(channel.id, 200), [channel.id])
  const [inserted, setInserted] = useState<ChatMessage[]>([])
  const [deleted, setDeleted] = useState<Set<string>>(new Set())
  const [text, setText] = useState('')
  const [sending, setSending] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [toDelete, setToDelete] = useState<ChatMessage | null>(null)
  const scrollRef = useRef<HTMLDivElement>(null)

  // Tell the provider which chat is open (no pop-ups for it, clears unread).
  useEffect(() => {
    setActiveChannel(channel.id)
    return () => setActiveChannel(null)
  }, [channel.id, setActiveChannel])

  // Live updates for this chat.
  useEffect(
    () =>
      subscribeMessages((e) => {
        if (e.type === 'insert' && e.message.channelId === channel.id) {
          setInserted((prev) => [...prev, e.message])
        } else if (e.type === 'delete') {
          setDeleted((prev) => new Set(prev).add(e.messageId))
        }
      }),
    [subscribeMessages, channel.id],
  )

  const seen = new Set<string>()
  const messages = [...(loaded.data ?? []), ...inserted]
    .filter((m) => {
      if (seen.has(m.id) || deleted.has(m.id)) return false
      seen.add(m.id)
      return true
    })
    .sort((a, b) => a.sentAt.localeCompare(b.sentAt))

  useEffect(() => {
    const el = scrollRef.current
    if (el) el.scrollTop = el.scrollHeight
  }, [messages.length, loaded.loading])

  // Real names: staff always show their real name; in a private student chat the
  // student's real name is shown too. In the group chat students keep their alias.
  const senders = usePeople(messages.map((m) => m.senderId))
  const nameOf = (m: ChatMessage): string => {
    const person = m.senderId ? senders[m.senderId] : undefined
    if (person && person.name && (m.senderRole !== 'user' || channel.type === 'user_admin')) return person.name
    return m.senderAlias
  }

  const send = async (e?: FormEvent) => {
    e?.preventDefault()
    const body = text.trim()
    if (!body || sending) return
    setSending(true)
    setError(null)
    try {
      const sent = await chatService.sendMessage(channel.id, body)
      setInserted((prev) => [...prev, sent])
      setText('')
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Message could not be sent.')
    } finally {
      setSending(false)
    }
  }

  const onKey = (e: KeyboardEvent<HTMLTextAreaElement>) => {
    if (e.key === 'Enter' && !e.shiftKey) {
      e.preventDefault()
      void send()
    }
  }

  return (
    <section className="thread">
      <header className="thread-head">
        <button type="button" className="icon-btn thread-back" onClick={onBack} aria-label="Back to chats">
          <Icon name="back" />
        </button>
        <Avatar name={title} src={avatarUrl} size={42} />
        <div>
          <strong>{title}</strong>
          <small>{subtitle}</small>
        </div>
      </header>

      <div className="thread-body" ref={scrollRef}>
        {loaded.error ? (
          <ErrorBox message={loaded.error} onRetry={loaded.reload} />
        ) : !loaded.data ? (
          <Spinner label="Loading messages…" />
        ) : messages.length === 0 ? (
          <EmptyState icon="chat" title="No messages yet" text="Say hello to start the conversation." />
        ) : (
          messages.map((m, i) => {
            const prev = messages[i - 1]
            const mine = m.senderId === profile.id
            const newDay = !prev || !sameDay(prev.sentAt, m.sentAt)
            const showName = !mine && (newDay || prev.senderId !== m.senderId)
            return (
              <div key={m.id}>
                {newDay && <div className="day-sep">{formatDay(m.sentAt)}</div>}
                <div className={mine ? 'msg mine' : 'msg'}>
                  <div className="bubble">
                    {showName && (
                      <span className="bubble-name">
                        {nameOf(m)}
                        {m.senderRole !== 'user' && <em>{ROLE_LABEL[m.senderRole]}</em>}
                      </span>
                    )}
                    <p>{m.body}</p>
                    <small>{formatTime(m.sentAt)}</small>
                    {canDelete && (
                      <button type="button" className="bubble-del" onClick={() => setToDelete(m)} aria-label="Delete message" title="Delete message">
                        <Icon name="trash" size={14} />
                      </button>
                    )}
                  </div>
                </div>
              </div>
            )
          })
        )}
      </div>

      <form className="composer" onSubmit={(e) => void send(e)}>
        {error && (
          <p className="form-error" role="alert">
            {error}
          </p>
        )}
        <div className="composer-row">
          <textarea
            rows={1}
            value={text}
            onChange={(e) => setText(e.target.value)}
            onKeyDown={onKey}
            placeholder="Write a message…  (Enter to send, Shift+Enter for a new line)"
            maxLength={1000}
            aria-label="Message"
          />
          <button type="submit" className="btn btn-primary send-btn" disabled={sending || !text.trim()} aria-label="Send message">
            <Icon name="send" size={18} />
          </button>
        </div>
      </form>

      {toDelete && (
        <ConfirmDialog
          title="Delete this message?"
          danger
          confirmLabel="Delete message"
          message={
            <>
              <p>
                <strong>{nameOf(toDelete)}</strong>: “{truncate(toDelete.body, 140)}”
              </p>
              <p className="muted">It disappears for everyone. Only delete messages that break the rules.</p>
            </>
          }
          onCancel={() => setToDelete(null)}
          onConfirm={async () => {
            await chatService.deleteMessage(toDelete.id)
            setDeleted((prev) => new Set(prev).add(toDelete.id))
            setToDelete(null)
          }}
        />
      )}
    </section>
  )
}

function NewStaffChatDialog({
  me,
  onClose,
  onOpen,
}: {
  me: { id: string; role: UserRole }
  onClose: () => void
  onOpen: (channelId: string) => void
}) {
  const staff = useAsync(() => listStaff(), [])
  const [busy, setBusy] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)

  // Admins talk to the super admin; the super admin talks to admins.
  const options: Person[] = (staff.data ?? []).filter(
    (p) => p.id !== me.id && (me.role === 'super_admin' ? p.role === 'admin' : p.role === 'super_admin'),
  )

  const open = async (p: Person) => {
    setBusy(p.id)
    setError(null)
    try {
      const channel = await chatService.getOrCreateAdminSuperAdminChannel(p.id)
      onOpen(channel.id)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not open the chat.')
      setBusy(null)
    }
  }

  return (
    <Modal title="New admin chat" subtitle="Private chat with a department admin" onClose={onClose} width={460}>
      {staff.error ? (
        <ErrorBox message={staff.error} onRetry={staff.reload} />
      ) : !staff.data ? (
        <Spinner />
      ) : options.length === 0 ? (
        <EmptyState icon="users" title="Nobody to chat with" />
      ) : (
        <ul className="pick-list">
          {options.map((p) => (
            <li key={p.id}>
              <button type="button" onClick={() => void open(p)} disabled={busy !== null}>
                <Avatar name={p.name} src={p.avatarUrl} size={38} />
                <span>
                  <strong>{p.name}</strong>
                  <small>
                    {ROLE_LABEL[p.role]}
                    {p.department ? ` · ${formatDepartmentLabel(p.department)}` : ''}
                  </small>
                </span>
                {busy === p.id && <span className="spinner" />}
              </button>
            </li>
          ))}
        </ul>
      )}
      {error && (
        <p className="form-error" role="alert">
          {error}
        </p>
      )}
    </Modal>
  )
}

function NewStudentChatDialog({
  me,
  channels,
  departments,
  onClose,
  onOpen,
}: {
  me: { role: UserRole; department: AdminDepartment | null }
  channels: ChatChannel[]
  departments: DepartmentRecord[]
  onClose: () => void
  onOpen: (channelId: string) => void
}) {
  const students = useAsync(() => listStudents(), [])
  const [search, setSearch] = useState('')
  const activeDeptKeys =
    departments.filter((d) => d.isActive).map((d) => d.departmentKey).length > 0
      ? departments.filter((d) => d.isActive).map((d) => d.departmentKey)
      : FALLBACK_DEPARTMENTS
  const [dept, setDept] = useState<AdminDepartment>(me.department ?? activeDeptKeys[0] ?? 'facilities')
  const [busy, setBusy] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)

  const isSuper = me.role === 'super_admin'
  const department: AdminDepartment = isSuper ? dept : (me.department ?? activeDeptKeys[0] ?? 'facilities')

  const q = search.trim().toLowerCase()
  const key = squash(search)
  const options = (students.data ?? []).filter(
    (p) =>
      !q ||
      p.name.toLowerCase().includes(q) ||
      p.alias.toLowerCase().includes(q) ||
      p.email.toLowerCase().includes(q) ||
      Boolean(key && (squash(p.id).includes(key) || squash(p.email).includes(key))),
  )

  const open = async (p: Person) => {
    setError(null)
    const existing = channels.find((c) => c.type === 'user_admin' && c.studentId === p.id && c.department === department)
    if (existing) {
      onOpen(existing.id)
      return
    }
    setBusy(p.id)
    try {
      const channel = await openStudentChat(p.id, department)
      onOpen(channel.id)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not open the chat.')
      setBusy(null)
    }
  }

  return (
    <Modal
      title="New student chat"
      subtitle={`Choose a student to talk to · ${formatDepartmentLabel(department, departments)} support`}
      onClose={onClose}
      width={480}
    >
      <label className="search">
        <Icon name="search" size={18} />
        <input
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          placeholder="Search by name, email or ID…"
          aria-label="Search students"
          autoFocus
        />
      </label>

      {isSuper && (
        <div className="dept-chips">
          {activeDeptKeys.map((d) => (
            <button key={d} type="button" className={dept === d ? 'tab active' : 'tab'} onClick={() => setDept(d)}>
              {formatDepartmentLabel(d, departments)}
            </button>
          ))}
        </div>
      )}

      {students.error ? (
        <ErrorBox message={students.error} onRetry={students.reload} />
      ) : !students.data ? (
        <Spinner />
      ) : options.length === 0 ? (
        <EmptyState
          icon="users"
          title="No students found"
          text={q ? 'Try a different name, email or ID.' : 'There are no students you can chat with yet.'}
        />
      ) : (
        <ul className="pick-list">
          {options.map((p) => (
            <li key={p.id}>
              <button type="button" onClick={() => void open(p)} disabled={busy !== null}>
                <Avatar name={p.name || p.alias} src={p.avatarUrl} size={38} />
                <span>
                  <strong>{p.name || p.alias}</strong>
                  <small>
                    ID {shortId(p.id)}
                    {p.email ? ` · ${p.email}` : ''}
                  </small>
                </span>
                {busy === p.id && <span className="spinner" />}
              </button>
            </li>
          ))}
        </ul>
      )}
      {error && (
        <p className="form-error" role="alert">
          {error}
        </p>
      )}
    </Modal>
  )
}

export default function ChatPage() {
  const profile = useProfile()
  const live = useLive()
  const [params, setParams] = useSearchParams()
  const selectedId = params.get('channel')
  const [search, setSearch] = useState('')
  const [dept, setDept] = useState<AdminDepartment | 'all'>('all')
  const [newChat, setNewChat] = useState(false)
  const [newStudentChat, setNewStudentChat] = useState(false)
  const ensuredStaffChat = useRef(false)

  const isSuper = profile.role === 'super_admin'
  const departmentsRes = useAsync(() => departmentService.getAllDepartments(), [])
  const departments = departmentsRes.data ?? []
  const deptKeys = departments.length > 0 ? departments.map((d) => d.departmentKey) : FALLBACK_DEPARTMENTS
  const channels = live.channels
  const community = channels.find((c) => c.type === 'community')
  const staffChannels = channels.filter((c) => c.type === 'admin_super_admin')
  const studentChannels = channels.filter((c) => c.type === 'user_admin')

  const staffKey = staffChannels.map((c) => c.id).join(',')
  const peers = useAsync(() => getChannelPeers(staffKey ? staffKey.split(',') : []), [staffKey])
  const people = usePeople([
    ...studentChannels.map((c) => c.studentId),
    ...Object.values(peers.data ?? {}).flat(),
  ])

  // Name of the other person in a staff chat. First choice: look the person up.
  // Backup: the chat is named "Name ↔ Name", so take the name that is not mine.
  const staffTitle = (c: ChatChannel): string => {
    const other = (peers.data?.[c.id] ?? []).find((id) => id !== profile.id)
    if (other && people[other]?.name) return people[other].name
    const mine = profile.displayName.trim().toLowerCase()
    const names = (c.name ?? '')
      .split('↔')
      .map((s) => s.trim())
      .filter(Boolean)
    const theirs = names.find((n) => n.toLowerCase() !== mine)
    return theirs ?? (isSuper ? 'Admin' : 'Super Admin')
  }

  const titleOf = (c: ChatChannel): string => {
    if (c.type === 'community') return c.name ?? 'Campus Safety Circle'
    if (c.type === 'user_admin') return personLabel(people, c.studentId, 'Student')
    return staffTitle(c)
  }
  const subtitleOf = (c: ChatChannel): string => {
    if (c.type === 'community') return 'Group chat · all students and staff'
    if (c.type === 'user_admin') return `${c.department ? formatDepartmentLabel(c.department, departments) : ''} support · started ${timeAgo(c.createdAt)}`
    return 'Private staff chat'
  }
  const avatarOf = (c: ChatChannel): string | null => {
    if (c.type === 'community') return null
    if (c.type === 'user_admin') return c.studentId ? (people[c.studentId]?.avatarUrl ?? null) : null
    const other = (peers.data?.[c.id] ?? []).find((id) => id !== profile.id)
    return other ? (people[other]?.avatarUrl ?? null) : null
  }

  // Search by name, or by ID (student ID / person ID / chat ID).
  const q = search.trim().toLowerCase()
  const matches = (c: ChatChannel) => {
    if (!q) return true
    if (titleOf(c).toLowerCase().includes(q)) return true
    const key = squash(search)
    if (!key) return false
    const ids = [c.id, c.studentId ?? '', ...(peers.data?.[c.id] ?? [])]
    if (ids.some((id) => id && squash(id).includes(key))) return true
    const email = c.studentId ? people[c.studentId]?.email : undefined
    return Boolean(email && squash(email).includes(key))
  }
  const visibleStudents = studentChannels.filter((c) => matches(c) && (dept === 'all' || c.department === dept))
  const visibleStaff = staffChannels.filter(matches)

  const selected = channels.find((c) => c.id === selectedId) ?? null
  // Only the Super Admin may delete, and never in private staff chats (evidence is kept).
  const canDelete = isSuper && selected?.type !== 'admin_super_admin'

  const select = (id: string | null) => setParams(id ? { channel: id } : {})

  // An admin only ever talks to the Super Admin, so that chat is created
  // automatically if it does not exist yet (no "+" button needed).
  const { reloadChannels } = live
  const needsStaffChat = !isSuper && Boolean(community) && staffChannels.length === 0
  useEffect(() => {
    if (!needsStaffChat || ensuredStaffChat.current) return
    ensuredStaffChat.current = true
    const timer = setTimeout(() => {
      void (async () => {
        try {
          const staff = await listStaff()
          const superAdmin = staff.find((p) => p.role === 'super_admin')
          if (superAdmin) {
            await chatService.getOrCreateAdminSuperAdminChannel(superAdmin.id)
            await reloadChannels()
          }
        } catch {
          // not fatal: the chat simply stays hidden until the next visit
        }
      })()
    }, 0)
    return () => clearTimeout(timer)
  }, [needsStaffChat, reloadChannels])

  const row = (c: ChatChannel, pinned = false) => (
    <li key={c.id}>
      <button type="button" className={c.id === selectedId ? 'conv active' : 'conv'} onClick={() => select(c.id)}>
        <Avatar name={titleOf(c)} src={avatarOf(c)} size={42} />
        <span className="conv-text">
          <strong>
            {pinned && <Icon name="pin" size={13} />} {titleOf(c)}
          </strong>
          <small>{subtitleOf(c)}</small>
        </span>
        {(live.channelUnread[c.id] ?? 0) > 0 && <span className="nav-badge">{live.channelUnread[c.id]}</span>}
      </button>
    </li>
  )

  return (
    <div className={selected ? 'chat has-selection' : 'chat'}>
      <aside className="chat-list">
        <label className="search">
          <Icon name="search" size={18} />
          <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Search by name or ID…" aria-label="Search chats" />
        </label>

        <ul>{community && matches(community) && row(community, true)}</ul>

        <div className="chat-section">
          <h4>{isSuper ? 'Admins' : 'Super Admin'}</h4>
          {isSuper && (
            <button type="button" className="icon-btn" onClick={() => setNewChat(true)} aria-label="Start a chat with an admin" title="Start a chat with an admin">
              <Icon name="plus" size={18} />
            </button>
          )}
        </div>
        <ul>
          {visibleStaff.map((c) => row(c))}
          {visibleStaff.length === 0 && <li className="conv-empty">{isSuper ? 'No admin chats yet' : 'Loading your Super Admin chat…'}</li>}
        </ul>

        <div className="chat-section">
          <h4>Students</h4>
          <button type="button" className="icon-btn" onClick={() => setNewStudentChat(true)} aria-label="Start a chat with a student" title="Start a chat with a student">
            <Icon name="plus" size={18} />
          </button>
        </div>
        {isSuper && (
          <div className="dept-chips">
            {(['all', ...deptKeys] as const).map((d) => (
              <button key={d} type="button" className={dept === d ? 'tab active' : 'tab'} onClick={() => setDept(d)}>
                {d === 'all' ? 'All' : formatDepartmentLabel(d, departments)}
              </button>
            ))}
          </div>
        )}
        <ul>
          {visibleStudents.map((c) => row(c))}
          {visibleStudents.length === 0 && <li className="conv-empty">No student chats yet</li>}
        </ul>
      </aside>

      {selected ? (
        <ChatThread
          key={selected.id}
          channel={selected}
          title={titleOf(selected)}
          subtitle={subtitleOf(selected)}
          avatarUrl={avatarOf(selected)}
          canDelete={canDelete}
          onBack={() => select(null)}
        />
      ) : (
        <section className="thread thread-empty">
          <EmptyState
            icon="chat"
            title="Select a conversation"
            text={
              isSuper
                ? 'You can read every student chat, talk to admins, and remove messages that break the rules.'
                : 'Chat with students from your department, the whole campus group, or the Super Admin.'
            }
            action={community && <Chip tone="primary">Tip: the pinned group chat is at the top</Chip>}
          />
        </section>
      )}

      {newStudentChat && (
        <NewStudentChatDialog
          me={{ role: profile.role, department: profile.department }}
          channels={channels}
          departments={departments}
          onClose={() => setNewStudentChat(false)}
          onOpen={(id) => {
            setNewStudentChat(false)
            void live.reloadChannels().then(() => select(id))
          }}
        />
      )}

      {newChat && (
        <NewStaffChatDialog
          me={{ id: profile.id, role: profile.role }}
          onClose={() => setNewChat(false)}
          onOpen={(id) => {
            setNewChat(false)
            void live.reloadChannels().then(() => select(id))
          }}
        />
      )}
    </div>
  )
}