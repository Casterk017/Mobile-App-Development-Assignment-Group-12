import { useState } from 'react'
import { NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom'
import { useAuth, useProfile } from '../auth/auth'
import Icon from '../components/Icons'
import type { IconName } from '../components/Icons'
import { NotificationBell, ToastViewport } from '../components/Notifications'
import { Avatar } from '../components/Ui'
import { ROLE_LABEL, formatDepartmentLabel } from '../format'
import LiveProvider from '../live/LiveProvider'
import { useLive } from '../live/live'
import { useTheme } from '../useTheme'
import ProfileDialog from './ProfileDialog'

interface NavItem {
  to: string
  label: string
  icon: IconName
  end?: boolean
}

function Shell() {
  const profile = useProfile()
  const { signOut } = useAuth()
  const live = useLive()
  const navigate = useNavigate()
  const location = useLocation()
  const { mode, toggle } = useTheme()
  const [profileOpen, setProfileOpen] = useState(false)

  const isSuper = profile.role === 'super_admin'
  const base = isSuper ? '/superadmin' : '/admin'
  const chatUnread = Object.values(live.channelUnread).reduce((a, b) => a + b, 0)

  const items: NavItem[] = [
    { to: base, label: 'Overview', icon: 'dashboard', end: true },
    { to: `${base}/reports`, label: 'Reports', icon: 'reports' },
    { to: `${base}/chat`, label: 'Chat', icon: 'chat' },
    ...(isSuper
      ? ([
          { to: `${base}/accounts`, label: 'Accounts', icon: 'users' },
          { to: `${base}/map`, label: 'Map', icon: 'map' },
        ] as NavItem[])
      : []),
  ]

  const current = items.find((i) => (i.end ? location.pathname === i.to : location.pathname.startsWith(i.to)))

  return (
    <div className="app">
      <aside className="sidebar">
        <div className="brand">
          <span className="brand-logo">
            <Icon name="shield" size={22} />
          </span>
          <div className="brand-text">
            <strong>Campus Safety</strong>
            <small>{isSuper ? 'Super Admin' : `${profile.department ? formatDepartmentLabel(profile.department) : ''} Admin`}</small>
          </div>
        </div>
        <nav>
          {items.map((item) => (
            <NavLink key={item.to} to={item.to} end={item.end} className="nav-link">
              <Icon name={item.icon} />
              <span>{item.label}</span>
              {item.icon === 'chat' && chatUnread > 0 && <span className="nav-badge">{chatUnread > 9 ? '9+' : chatUnread}</span>}
              {item.icon === 'users' && live.pendingAdminCount > 0 && (
                <span className="nav-badge nav-badge-warn" title="Unassigned admins awaiting department">
                  {live.pendingAdminCount > 9 ? '9+' : live.pendingAdminCount}
                </span>
              )}
            </NavLink>
          ))}
        </nav>
      </aside>

      <div className="main">
        <header className="topbar">
          <h1>{current?.label ?? 'Dashboard'}</h1>
          <div className="topbar-actions">
            <button
              type="button"
              className="icon-btn icon-btn-lg"
              onClick={toggle}
              aria-label={mode === 'dark' ? 'Switch to light mode' : 'Switch to dark mode'}
              title={mode === 'dark' ? 'Light mode' : 'Dark mode'}
            >
              <Icon name={mode === 'dark' ? 'sun' : 'moon'} />
            </button>
            <NotificationBell base={base} />
            <button type="button" className="profile-chip" onClick={() => setProfileOpen(true)}>
              <Avatar name={profile.displayName} src={profile.avatarUrl} size={34} />
              <span className="profile-chip-text">
                <strong>{profile.displayName}</strong>
                <small>{ROLE_LABEL[profile.role]}</small>
              </span>
            </button>
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              onClick={() => {
                void signOut().then(() => navigate('/login', { replace: true }))
              }}
            >
              <Icon name="logout" size={16} /> <span className="hide-sm">Sign out</span>
            </button>
          </div>
        </header>

        <main className="content">
          <Outlet />
        </main>
      </div>

      {profileOpen && <ProfileDialog onClose={() => setProfileOpen(false)} />}
      <ToastViewport base={base} />
    </div>
  )
}

export default function AdminLayout() {
  const { profile } = useAuth()
  if (!profile) return null
  return (
    <LiveProvider profile={profile}>
      <Shell />
    </LiveProvider>
  )
}
