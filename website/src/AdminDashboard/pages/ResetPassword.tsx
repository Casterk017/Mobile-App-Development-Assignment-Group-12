// Page opened from the "reset password" email link.
import { useState } from 'react'
import type { FormEvent } from 'react'
import { Link } from 'react-router-dom'
import { authService } from '../../Database'
import { changeMyPassword } from '../api'
import { Spinner } from '../components/Ui'
import { useAsync } from '../hooks/useAsync'
import { errorMessage } from '../format'

export default function ResetPassword() {
  // The email link signs the person in temporarily; we check that here.
  const session = useAsync(() => authService.getCurrentProfile(), [])
  const [password, setPassword] = useState('')
  const [confirm, setConfirm] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [done, setDone] = useState(false)

  const submit = async (e: FormEvent) => {
    e.preventDefault()
    if (password.length < 8) return setError('Use at least 8 characters.')
    if (password !== confirm) return setError('The two passwords do not match.')
    setBusy(true)
    setError(null)
    try {
      await changeMyPassword(password)
      await authService.signOut()
      setDone(true)
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="auth-panel auth-solo">
      <div className="auth-card">
        {session.loading ? (
          <Spinner label="Checking your link…" />
        ) : done ? (
          <>
            <h2>Password updated</h2>
            <p className="muted">
              Use your new password next time you sign in. Students can now return to the mobile app.
            </p>
            <Link className="btn btn-primary btn-block" to="/login">
              Go to sign in
            </Link>
          </>
        ) : !session.data ? (
          <>
            <h2>Link expired</h2>
            <p className="muted">This reset link is invalid or has expired. Please request a new one.</p>
            <Link className="btn btn-primary btn-block" to="/login">
              Back to sign in
            </Link>
          </>
        ) : (
          <form onSubmit={(e) => void submit(e)}>
            <h2>Choose a new password</h2>
            <p className="muted">Signed in as {session.data.email}</p>
            <label className="field">
              <span>New password</span>
              <input type="password" autoComplete="new-password" value={password} onChange={(e) => setPassword(e.target.value)} required />
            </label>
            <label className="field">
              <span>Confirm new password</span>
              <input type="password" autoComplete="new-password" value={confirm} onChange={(e) => setConfirm(e.target.value)} required />
            </label>
            {error && (
              <p className="form-error" role="alert">
                {error}
              </p>
            )}
            <button className="btn btn-primary btn-block" type="submit" disabled={busy}>
              {busy ? 'Saving…' : 'Save new password'}
            </button>
          </form>
        )}
      </div>
    </div>
  )
}
