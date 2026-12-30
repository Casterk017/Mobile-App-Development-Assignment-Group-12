import { useState } from 'react'
import type { FormEvent } from 'react'
import { Link, Navigate } from 'react-router-dom'
import { authService } from '../../Database'
import Icon from '../components/Icons'
import { useAuth } from '../auth/auth'
import { homeFor } from '../auth/routes'
import { errorMessage } from '../format'

export default function Login() {
  const { profile, loading, configError, signIn } = useAuth()
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [show, setShow] = useState(false)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [forgot, setForgot] = useState(false)
  const [sent, setSent] = useState(false)

  if (!loading && profile) return <Navigate to={homeFor(profile.role)} replace />

  const onSubmit = async (e: FormEvent) => {
    e.preventDefault()
    setBusy(true)
    setError(null)
    try {
      if (forgot) {
        await authService.requestPasswordReset(email, `${window.location.origin}/reset-password`)
        setSent(true)
      } else {
        await signIn(email, password)
      }
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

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
        <form className="auth-card" onSubmit={(e) => void onSubmit(e)}>
          <h2>{forgot ? 'Reset your password' : 'Welcome back'}</h2>
          <p className="muted">
            {forgot
              ? 'Enter your email and we will send you a link to choose a new password.'
              : 'Sign in with your administrator account.'}
          </p>

          {configError && (
            <p className="form-error" role="alert">
              {configError}
            </p>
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

          {!forgot && (
            <label className="field">
              <span>Password</span>
              <div className="input-wrap">
                <input
                  type={show ? 'text' : 'password'}
                  autoComplete="current-password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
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
            {busy ? 'Please wait…' : forgot ? 'Send reset link' : 'Sign in'}
          </button>

          <button
            type="button"
            className="link-btn center"
            onClick={() => {
              setForgot((f) => !f)
              setError(null)
              setSent(false)
            }}
          >
            {forgot ? 'Back to sign in' : 'Forgot password?'}
          </button>

          <Link to="/" className="link-btn center">
            ← Back to home / Download Android app
          </Link>
        </form>
      </main>
    </div>
  )
}
