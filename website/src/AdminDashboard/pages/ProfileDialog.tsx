import { useEffect, useRef, useState } from 'react'
import type { ChangeEvent } from 'react'
import { authService } from '../../Database'
import { changeMyPassword, clearPeopleCache, updateMyProfile } from '../api'
import { useAuth, useProfile } from '../auth/auth'
import Icon from '../components/Icons'
import { Modal } from '../components/Modal'
import { Avatar, Chip, CopyButton } from '../components/Ui'
import { ROLE_LABEL, errorMessage, formatDateTime, formatDepartmentLabel } from '../format'
import { useLive } from '../live/live'

const MAX_AVATAR_BYTES = 5 * 1024 * 1024
const ALLOWED_AVATAR_TYPES = new Set(['image/jpeg', 'image/png', 'image/webp'])

export default function ProfileDialog({ onClose }: { onClose: () => void }) {
  const profile = useProfile()
  const { refreshProfile } = useAuth()
  const live = useLive()
  const fileInputRef = useRef<HTMLInputElement>(null)

  const [name, setName] = useState(profile.displayName)
  const [alias, setAlias] = useState(profile.publicAlias)
  const [selectedFile, setSelectedFile] = useState<File | null>(null)
  const [previewUrl, setPreviewUrl] = useState<string | null>(null)
  const [removePhoto, setRemovePhoto] = useState(false)

  const [changePw, setChangePw] = useState(false)
  const [current, setCurrent] = useState('')
  const [next, setNext] = useState('')
  const [confirm, setConfirm] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    if (!selectedFile) {
      setPreviewUrl(null)
      return
    }
    const url = URL.createObjectURL(selectedFile)
    setPreviewUrl(url)
    return () => URL.revokeObjectURL(url)
  }, [selectedFile])

  const displayedAvatar = removePhoto ? null : (previewUrl ?? profile.avatarUrl)
  const nameChanged = name.trim() !== profile.displayName || alias.trim() !== profile.publicAlias
  const avatarChanged = Boolean(selectedFile) || (removePhoto && Boolean(profile.avatarUrl))
  const dirty = nameChanged || avatarChanged || (changePw && (current || next || confirm) !== '')

  const onFileSelected = (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    e.target.value = ''
    if (!file) return
    setError(null)

    if (!ALLOWED_AVATAR_TYPES.has(file.type.toLowerCase())) {
      setError('Profile picture must be a JPG, PNG, or WebP image.')
      return
    }
    if (file.size > MAX_AVATAR_BYTES) {
      setError('Profile picture must be 5 MB or smaller.')
      return
    }
    setSelectedFile(file)
    setRemovePhoto(false)
  }

  const onRemovePhoto = () => {
    setError(null)
    setSelectedFile(null)
    setRemovePhoto(true)
  }

  const save = async () => {
    setError(null)
    if (name.trim().length < 1 || name.trim().length > 60) return setError('Name must be 1 to 60 characters.')
    if (alias.trim().length < 1 || alias.trim().length > 60) return setError('Chat alias must be 1 to 60 characters.')
    if (changePw) {
      if (!current) return setError('Enter your current password.')
      if (next.length < 8) return setError('New password must be at least 8 characters.')
      if (next !== confirm) return setError('The new passwords do not match.')
      if (next === current) return setError('The new password must be different from the current one.')
    }

    setBusy(true)
    try {
      if (changePw) {
        // Re-checks the current password first (signs in again with it).
        await authService.signInAdmin(profile.email, current)
        await changeMyPassword(next)
      }
      if (selectedFile) {
        await authService.uploadMyAvatar(selectedFile)
      } else if (removePhoto && profile.avatarUrl) {
        await authService.removeMyAvatar()
      }
      if (nameChanged) {
        await updateMyProfile(profile.id, { displayName: name, publicAlias: alias })
      }
      if (nameChanged || avatarChanged) {
        clearPeopleCache()
      }
      await refreshProfile()
      live.showToast(
        'success',
        'Profile saved',
        changePw
          ? 'Use your new password the next time you sign in.'
          : avatarChanged
            ? 'Your profile picture has been updated.'
            : undefined,
      )
      onClose()
    } catch (err) {
      const message = errorMessage(err)
      setError(message === 'Wrong email or password.' ? 'Your current password is not correct.' : message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <Modal
      title="My profile"
      onClose={busy ? () => undefined : onClose}
      footer={
        <>
          <button type="button" className="btn btn-secondary" onClick={onClose} disabled={busy}>
            Cancel
          </button>
          <button type="button" className="btn btn-primary" onClick={() => void save()} disabled={busy || !dirty}>
            {busy ? 'Saving…' : 'Save'}
          </button>
        </>
      }
    >
      <div className="profile-top">
        <Avatar name={name || profile.displayName} src={displayedAvatar} size={72} />
        <div className="profile-top-info">
          <strong>{profile.displayName}</strong>
          <div className="chip-row">
            <Chip tone="primary">{ROLE_LABEL[profile.role]}</Chip>
            {profile.department && <Chip>{formatDepartmentLabel(profile.department)}</Chip>}
          </div>
          <div className="profile-avatar-actions">
            <input
              ref={fileInputRef}
              type="file"
              accept="image/jpeg,image/png,image/webp"
              onChange={onFileSelected}
              hidden
            />
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              disabled={busy}
              onClick={() => fileInputRef.current?.click()}
            >
              <Icon name="image" size={15} /> {displayedAvatar ? 'Change photo' : 'Upload photo'}
            </button>
            {displayedAvatar && (
              <button
                type="button"
                className="btn btn-danger-ghost btn-sm"
                disabled={busy}
                onClick={onRemovePhoto}
              >
                <Icon name="trash" size={15} /> Remove
              </button>
            )}
          </div>
          <small className="profile-avatar-hint muted">JPG, PNG or WebP · max 5 MB</small>
        </div>
      </div>

      <label className="field">
        <span>Name</span>
        <input value={name} onChange={(e) => setName(e.target.value)} maxLength={60} />
      </label>
      <label className="field">
        <span>Chat alias (shown in chat and rankings)</span>
        <input value={alias} onChange={(e) => setAlias(e.target.value)} maxLength={60} />
      </label>

      <div className="field">
        <span>ID</span>
        <div className="readonly">
          <code>{profile.id}</code>
          <CopyButton value={profile.id} label="Copy ID" />
        </div>
      </div>
      <div className="field">
        <span>Email</span>
        <div className="readonly">{profile.email}</div>
      </div>
      <div className="field">
        <span>Member since</span>
        <div className="readonly">{formatDateTime(profile.createdAt)}</div>
      </div>

      <div className="field">
        <span>Password</span>
        {!changePw ? (
          <div className="readonly">
            <span>••••••••••</span>
            <button type="button" className="link-btn" onClick={() => setChangePw(true)}>
              Change password
            </button>
          </div>
        ) : (
          <div className="pw-box">
            <input type="password" autoComplete="current-password" placeholder="Current password" value={current} onChange={(e) => setCurrent(e.target.value)} />
            <input type="password" autoComplete="new-password" placeholder="New password (min 8 characters)" value={next} onChange={(e) => setNext(e.target.value)} />
            <input type="password" autoComplete="new-password" placeholder="Confirm new password" value={confirm} onChange={(e) => setConfirm(e.target.value)} />
            <button
              type="button"
              className="link-btn"
              onClick={() => {
                setChangePw(false)
                setCurrent('')
                setNext('')
                setConfirm('')
              }}
            >
              Keep my current password
            </button>
          </div>
        )}
      </div>

      {error && (
        <p className="form-error" role="alert">
          {error}
        </p>
      )}
    </Modal>
  )
}
