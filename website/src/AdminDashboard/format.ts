// Small helpers shared by all pages: labels, dates, error text.
import { DatabaseException } from '../Database'
import type { DepartmentRecord, ReportStatus, UserRole } from '../Database'

export const DEPARTMENT_LABEL: Record<string, string> = {
  facilities: 'Facilities',
  cleaner: 'Cleaner',
  parking: 'Parking',
  security: 'Security',
}

/**
 * Formats any dynamic department key into a human-friendly label.
 * Checks loaded `departments` first, then default known labels, then title-cases the key.
 */
export function formatDepartmentLabel(
  key: string | null | undefined,
  departments?: DepartmentRecord[] | null,
): string {
  if (!key) return ''
  const match = departments?.find((d) => d.departmentKey === key)
  if (match) return match.displayLabel
  if (DEPARTMENT_LABEL[key]) return DEPARTMENT_LABEL[key]
  return key
    .split('_')
    .filter(Boolean)
    .map((part) => part.charAt(0).toUpperCase() + part.slice(1))
    .join(' ')
}

export const STATUS_LABEL: Record<ReportStatus, string> = {
  pending: 'Pending',
  in_progress: 'In progress',
  resolved: 'Resolved',
  rejected: 'Rejected',
}

export const ROLE_LABEL: Record<UserRole, string> = {
  user: 'Student',
  admin: 'Admin',
  super_admin: 'Super Admin',
}

const dateTimeFmt = new Intl.DateTimeFormat('en-GB', {
  day: '2-digit',
  month: 'short',
  year: 'numeric',
  hour: 'numeric',
  minute: '2-digit',
})

const dayFmt = new Intl.DateTimeFormat('en-GB', {
  weekday: 'long',
  day: 'numeric',
  month: 'long',
})

const timeFmt = new Intl.DateTimeFormat('en-GB', { hour: 'numeric', minute: '2-digit' })

export function formatDateTime(iso: string): string {
  return dateTimeFmt.format(new Date(iso))
}

export function formatDay(iso: string): string {
  return dayFmt.format(new Date(iso))
}

export function formatTime(iso: string): string {
  return timeFmt.format(new Date(iso))
}

/** "5m ago", "3h ago", "2d ago" or a normal date for older items. */
export function timeAgo(iso: string): string {
  const seconds = Math.max(0, Math.round((Date.now() - new Date(iso).getTime()) / 1000))
  if (seconds < 60) return 'just now'
  const minutes = Math.round(seconds / 60)
  if (minutes < 60) return `${minutes}m ago`
  const hours = Math.round(minutes / 60)
  if (hours < 24) return `${hours}h ago`
  const days = Math.round(hours / 24)
  if (days < 7) return `${days}d ago`
  return dateTimeFmt.format(new Date(iso))
}

export function sameDay(a: string, b: string): boolean {
  return new Date(a).toDateString() === new Date(b).toDateString()
}

export function shortId(id: string): string {
  return id.slice(0, 8).toUpperCase()
}

export function initials(name: string): string {
  const parts = name.replace(/[^\p{L}\p{N} ]/gu, '').trim().split(/\s+/).filter(Boolean)
  if (parts.length === 0) return '?'
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase()
  return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase()
}

export function truncate(text: string, max: number): string {
  return text.length > max ? `${text.slice(0, max - 1)}…` : text
}

/** Turns any thrown error into a sentence that is safe to show on screen. */
export function errorMessage(err: unknown): string {
  if (err instanceof DatabaseException) {
    const text = err.message.toLowerCase()
    if (text.includes('invalid login credentials')) return 'Wrong email or password.'
    if (err.code === 'forbidden_portal_access') {
      return 'This portal is for administrators only. Students should use the mobile app.'
    }
    if (text.includes('failed to fetch') || text.includes('networkerror')) {
      return 'Cannot reach the server. Check your internet connection and the .env settings.'
    }
    return err.message
  }
  if (err instanceof Error) return err.message
  return 'Something went wrong. Please try again.'
}
