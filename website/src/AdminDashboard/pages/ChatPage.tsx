// Telegram-style chat: conversation list on the left, messages on the right.
//  1. Pinned: "Campus Safety Circle"  (group chat of all students + staff)
//  2. Staff chats (Admin <-> Super Admin)
//  3. Student chats (personal chats with students)
import { useEffect, useRef, useState } from 'react'
import type { FormEvent, KeyboardEvent } from 'react'
import { useSearchParams } from 'react-router-dom'
import { chatService } from '../../Database'
import type { AdminDepartment, ChatChannel, ChatMessage, UserRole } from '../../Database'
import { getChannelPeers, listStaff } from '../api'
import type { Person } from '../api'
import { useProfile } from '../auth/auth'
import Icon from '../components/Icons'
import { ConfirmDialog, Modal } from '../components/Modal'
import { Avatar, Chip, EmptyState, ErrorBox, Spinner } from '../components/Ui'
import { DEPARTMENT_LABEL, ROLE_LABEL, formatDay, formatTime, sameDay, shortId, timeAgo, truncate } from '../format'
import { useAsync } from '../hooks/useAsync'
import { personLabel, usePeople } from '../hooks/usePeople'
import { useLive } from '../live/live'

const DEPARTMENTS: AdminDepartment[] = ['facilities', 'cleaner', 'parking', 'security']

function ChatThread({
  channel,
  title,
  subtitle,
  canDelete,
  onBack,
}: {
  channel: ChatChannel
  title: string
  subtitle: string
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
        <Avatar name={title} size={42} />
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
                        {m.senderAlias}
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
                <strong>{toDelete.senderAlias}</strong>: “{truncate(toDelete.body, 140)}”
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
    <Modal title="New staff chat" subtitle="Private chat between an admin and the Super Admin" onClose={onClose} width={460}>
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
                <Avatar name={p.name} size={38} />
                <span>
                  <strong>{p.name}</strong>
                  <small>
                    {ROLE_LABEL[p.role]}
                    {p.department ? ` · ${DEPARTMENT_LABEL[p.department]}` : ''}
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

  const isSuper = profile.role === 'super_admin'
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

  const titleOf = (c: ChatChannel): string => {
    if (c.type === 'community') return c.name ?? 'Campus Safety Circle'
    if (c.type === 'user_admin') return personLabel(people, c.studentId, 'Student')
    const other = (peers.data?.[c.id] ?? []).find((id) => id !== profile.id)
    return other ? personLabel(people, other, 'Staff') : `Staff chat ${shortId(c.id).slice(0, 4)}`
  }
  const subtitleOf = (c: ChatChannel): string => {
    if (c.type === 'community') return 'Group chat · all students and staff'
    if (c.type === 'user_admin') return `${c.department ? DEPARTMENT_LABEL[c.department] : ''} support · started ${timeAgo(c.createdAt)}`
    return 'Private staff chat'
  }

  const q = search.trim().toLowerCase()
  const matches = (c: ChatChannel) => !q || titleOf(c).toLowerCase().includes(q)
  const visibleStudents = studentChannels.filter((c) => matches(c) && (dept === 'all' || c.department === dept))
  const visibleStaff = staffChannels.filter(matches)

  const selected = channels.find((c) => c.id === selectedId) ?? null
  // Only the Super Admin may delete, and never in private staff chats (evidence is kept).
  const canDelete = isSuper && selected?.type !== 'admin_super_admin'

  const select = (id: string | null) => setParams(id ? { channel: id } : {})

  const row = (c: ChatChannel, pinned = false) => (
    <li key={c.id}>
      <button type="button" className={c.id === selectedId ? 'conv active' : 'conv'} onClick={() => select(c.id)}>
        <Avatar name={titleOf(c)} size={42} />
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
          <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="Search chats…" aria-label="Search chats" />
        </label>

        <ul>{community && matches(community) && row(community, true)}</ul>

        <div className="chat-section">
          <h4>Staff</h4>
          <button type="button" className="icon-btn" onClick={() => setNewChat(true)} aria-label="Start a staff chat" title="Start a staff chat">
            <Icon name="plus" size={18} />
          </button>
        </div>
        <ul>
          {visibleStaff.map((c) => row(c))}
          {visibleStaff.length === 0 && <li className="conv-empty">No staff chats yet</li>}
        </ul>

        <div className="chat-section">
          <h4>Students</h4>
        </div>
        {isSuper && (
          <div className="dept-chips">
            {(['all', ...DEPARTMENTS] as const).map((d) => (
              <button key={d} type="button" className={dept === d ? 'tab active' : 'tab'} onClick={() => setDept(d)}>
                {d === 'all' ? 'All' : DEPARTMENT_LABEL[d]}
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
