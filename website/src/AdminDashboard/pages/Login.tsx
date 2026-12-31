import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { Link, Navigate } from 'react-router-dom'
import { DEFAULT_ADMIN_DEPARTMENTS, accountService, authService, departmentService } from '../../Database'
import type { DepartmentRecord } from '../../Database'
import Icon from '../components/Icons'
import { Chip } from '../components/Ui'
import { useAuth } from '../auth/auth'
import { homeFor } from '../auth/routes'
import { errorMessage, formatDepartmentLabel } from '../format'

type AuthMode = 'signin' | 'signup' | 'forgot'

export default function Login() {
  const { profile, loading, configError, signIn, signOut, refreshProfile } = useAuth()
  const [mode, setMode] = useState<AuthMode>('signin')

  // Shared / sign-in fields
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [show, setShow] = useState(false)

  // Admin sign-up fields
  const [displayName, setDisplayName] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')
  const [requestedDepartment, setRequestedDepartment] = useState('')
  const [departments, setDepartments] = useState<DepartmentRecord[]>([])

  // Status feedback
  const [busy, setBusy] = useState(false)
  const [checking, setChecking] = useState(false)
  const [statusMessage, setStatusMessage] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [sent, setSent] = useState(false)
  const [signupDone, setSignupDone] = useState(false)

  useEffect(() => {
    let active = true
    departmentService
      .getActiveDepartments()
      .then((list) => {
        if (active) setDepartments(list)
      })
      .catch(() => {
        // Fall back to default department list if table isn't migrated yet
      })
    return () => {
      active = false
    }
  }, [])

  // Redirect to dashboard only if super_admin or regular admin WITH an assigned department.
  if (!loading && profile && (profile.role === 'super_admin' || Boolean(profile.department))) {
    return <Navigate to={homeFor(profile.role)} replace />
  }

  const departmentOptions =
    departments.length > 0
      ? departments.map((d) => ({ key: d.departmentKey, label: d.displayLabel }))
      : DEFAULT_ADMIN_DEPARTMENTS.map((k) => ({ key: k, label: formatDepartmentLabel(k) }))

  const switchMode = (next: AuthMode) => {
    setMode(next)
    setError(null)
    setSent(false)
    setSignupDone(false)
  }

  const onSubmit = async (e: FormEvent) => {
    e.preventDefault()
    setError(null)
    setSent(false)

    if (mode === 'signup') {
      if (!displayName.trim()) return setError('Please enter your full name.')
      if (password.length < 8) return setError('Password must be at least 8 characters.')
      if (password !== confirmPassword) return setError('Passwords do not match.')
    }

    setBusy(true)
    try {
      if (mode === 'forgot') {
        await authService.requestPasswordReset(email, `${window.location.origin}/reset-password`)
        setSent(true)
      } else if (mode === 'signup') {
        await accountService.registerAdminAccount({
          email,
          password,
          displayName,
          requestedDepartment: requestedDepartment || undefined,
        })
        setSignupDone(true)
        setPassword('')
        setConfirmPassword('')
      } else {
        await signIn(email, password)
      }
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  const checkAssignmentStatus = async () => {
    setChecking(true)
    setStatusMessage(null)
    try {
      await refreshProfile()
      setStatusMessage('Still waiting for a Super Admin to assign your department. Please check again shortly.')
    } catch (err) {
      setStatusMessage(errorMessage(err))
    } finally {
      setChecking(false)
    }
  }

  // Unassigned admin signed in: hold cleanly on "Waiting for Department Assignment" gate.
  const isPendingAdmin = !loading && profile && profile.role === 'admin' && !profile.department

  return (
    <div className="auth-shell">
      <aside className="auth-hero">
        <span className="auth-logo">
          <Icon name="shield" size={30} />
        </span>
        <h1>Campus Safety</h1>
        <p>Admin portal for incident reports, live chat and campus-wide insights.</p>
        <ul>
          <li>
            <Icon name="reports" size={18} /> Review and resolve reports for your department
          </li>
          <li>
            <Icon name="chat" size={18} /> Talk to students and staff in real time
          </li>
          <li>
            <Icon name="trophy" size={18} /> Track rankings and analytics
          </li>
        </ul>
      </aside>

      <main className="auth-panel">
        {isPendingAdmin ? (
          <div className="auth-card pending-gate">
            <span className="pending-gate-icon">
              <Icon name="clock" size={28} />
            </span>
            <h2>Waiting for department assignment</h2>
            <p className="muted">
              Your administrator account is active, but a <strong>Super Admin</strong> must assign your department before you can access the dashboard.
            </p>

            <div className="pending-gate-info">
              <div>
                <small className="muted">Signed in as</small>
                <strong>{profile.displayName}</strong>
                <span>{profile.email}</span>
              </div>
              <div className="chip-row">
                <Chip tone="primary">Admin</Chip>
                <Chip tone="warn">Pending department</Chip>
                {profile.requestedDepartment && (
                  <Chip>Requested: {formatDepartmentLabel(profile.requestedDepartment, departments)}</Chip>
                )}
              </div>
            </div>

            {statusMessage && (
              <p className="form-ok" role="status">
                {statusMessage}
              </p>
            )}

            <button
              type="button"
              className="btn btn-primary btn-block"
              disabled={checking}
              onClick={() => void checkAssignmentStatus()}
            >
              <Icon name="refresh" size={16} />
              {checking ? 'Checking status…' : 'Check approval status'}
            </button>

            <button
              type="button"
              className="btn btn-secondary btn-block"
              onClick={() => void signOut()}
            >
              <Icon name="logout" size={16} /> Sign out
            </button>

            <Link to="/" className="link-btn center">
              ← Back to home / Download Android app
            </Link>
          </div>
        ) : (
          <form className="auth-card" onSubmit={(e) => void onSubmit(e)}>
            {mode !== 'forgot' && (
              <div className="auth-tabs" role="tablist" aria-label="Authentication mode">
                <button
                  type="button"
                  role="tab"
                  aria-selected={mode === 'signin'}
                  className={mode === 'signin' ? 'auth-tab active' : 'auth-tab'}
                  onClick={() => switchMode('signin')}
                >
                  Admin Sign In
                </button>
                <button
                  type="button"
                  role="tab"
                  aria-selected={mode === 'signup'}
                  className={mode === 'signup' ? 'auth-tab active' : 'auth-tab'}
                  onClick={() => switchMode('signup')}
                >
                  Admin Sign Up
                </button>
              </div>
            )}

            <h2>
              {mode === 'forgot'
                ? 'Reset your password'
                : mode === 'signup'
                  ? 'Request admin access'
                  : 'Welcome back'}
            </h2>
            <p className="muted">
              {mode === 'forgot'
                ? 'Enter your email and we will send you a link to choose a new password.'
                : mode === 'signup'
                  ? 'Create an administrator account. A Super Admin will review and assign your department.'
                  : 'Sign in with your administrator account.'}
            </p>

            {configError && (
              <p className="form-error" role="alert">
                {configError}
              </p>
            )}

            {signupDone ? (
              <div className="stack">
                <div className="form-ok" role="status">
                  <strong>Admin account created!</strong> Your account is pending department assignment by a Super Admin. You can sign in now to check your status.
                </div>
                <button
                  type="button"
                  className="btn btn-primary btn-block"
                  onClick={() => switchMode('signin')}
                >
                  Continue to Sign In
                </button>
              </div>
            ) : (
              <>
                {mode === 'signup' && (
                  <label className="field">
                    <span>Full name</span>
                    <input
                      type="text"
                      autoComplete="name"
                      value={displayName}
                      onChange={(e) => setDisplayName(e.target.value)}
                      placeholder="e.g. Alex Tan"
                      maxLength={60}
                      required
                    />
                  </label>
                )}

                <label className="field">
                  <span>Email</span>
                  <input
                    type="email"
                    autoComplete="username"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    placeholder="you@uts.edu.my"
                    required
                  />
                </label>

                {mode !== 'forgot' && (
                  <label className="field">
                    <span>Password{mode === 'signup' ? ' (min 8 characters)' : ''}</span>
                    <div className="input-wrap">
                      <input
                        type={show ? 'text' : 'password'}
                        autoComplete={mode === 'signup' ? 'new-password' : 'current-password'}
                        value={password}
                        onChange={(e) => setPassword(e.target.value)}
                        minLength={mode === 'signup' ? 8 : undefined}
                        required
                      />
                      <button
                        type="button"
                        className="icon-btn"
                        onClick={() => setShow((s) => !s)}
                        aria-label={show ? 'Hide password' : 'Show password'}
                      >
                        <Icon name={show ? 'eyeOff' : 'eye'} size={18} />
                      </button>
                    </div>
                  </label>
                )}

                {mode === 'signup' && (
                  <>
                    <label className="field">
                      <span>Confirm password</span>
                      <input
                        type={show ? 'text' : 'password'}
                        autoComplete="new-password"
                        value={confirmPassword}
                        onChange={(e) => setConfirmPassword(e.target.value)}
                        minLength={8}
                        required
                      />
                    </label>

                    <label className="field">
                      <span>Preferred department (optional)</span>
                      <select
                        value={requestedDepartment}
                        onChange={(e) => setRequestedDepartment(e.target.value)}
                      >
                        <option value="">Let Super Admin decide</option>
                        {departmentOptions.map((d) => (
                          <option key={d.key} value={d.key}>
                            {d.label}
                          </option>
                        ))}
                      </select>
                    </label>
                  </>
                )}

                {error && (
                  <p className="form-error" role="alert">
                    {error}
                  </p>
                )}
                {sent && (
                  <p className="form-ok" role="status">
                    If that email belongs to an account, a reset link is on its way.
                  </p>
                )}

                <button type="submit" className="btn btn-primary btn-block" disabled={busy || loading}>
                  {busy
                    ? 'Please wait…'
                    : mode === 'forgot'
                      ? 'Send reset link'
                      : mode === 'signup'
                        ? 'Create admin account'
                        : 'Sign in'}
                </button>
              </>
            )}

            {mode === 'signin' && (
              <button
                type="button"
                className="link-btn center"
                onClick={() => switchMode('forgot')}
              >
                Forgot password?
              </button>
            )}
            {mode === 'forgot' && (
              <button
                type="button"
                className="link-btn center"
                onClick={() => switchMode('signin')}
              >
                Back to sign in
              </button>
            )}

            <p className="auth-notice">
              This website is strictly for Campus Safety administrators. Students should sign up inside the Android mobile app.
            </p>

            <Link to="/" className="link-btn center">
              ← Back to home / Download Android app
            </Link>
          </form>
        )}
      </main>
    </div>
  )
}
