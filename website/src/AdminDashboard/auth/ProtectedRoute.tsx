import { Navigate } from 'react-router-dom'
import type { ReactNode } from 'react'
import { Spinner } from '../components/Ui'
import { useAuth } from './auth'
import { homeFor } from './routes'

/**
 * Blocks a page until the right kind of admin is logged in.
 * - not logged in                     -> /login
 * - unassigned admin (no department)  -> /login (shows "Waiting for Department Assignment")
 * - admin on a super page             -> sent back to /admin (and the other way round)
 */
export default function ProtectedRoute({
  role,
  children,
}: {
  role: 'admin' | 'super_admin'
  children: ReactNode
}) {
  const { profile, loading } = useAuth()

  if (loading) {
    return (
      <div className="fullpage">
        <Spinner label="Checking your session…" />
      </div>
    )
  }
  if (!profile) return <Navigate to="/login" replace />
  if (profile.role === 'admin' && !profile.department) return <Navigate to="/login" replace />
  if (profile.role !== role) return <Navigate to={homeFor(profile.role)} replace />
  return <>{children}</>
}
