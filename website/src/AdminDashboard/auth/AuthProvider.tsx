import { useCallback, useEffect, useMemo, useState } from 'react'
import type { ReactNode } from 'react'
import { authService } from '../../Database'
import type { Profile } from '../../Database'
import { errorMessage } from '../format'
import { AuthContext } from './auth'
import type { AuthState } from './auth'

export default function AuthProvider({ children }: { children: ReactNode }) {
  const [profile, setProfile] = useState<Profile | null>(null)
  const [loading, setLoading] = useState(true)
  const [configError, setConfigError] = useState<string | null>(null)

  // On page load: restore the saved Supabase session (so refresh keeps you logged in).
  useEffect(() => {
    let active = true

    authService
      .getCurrentProfile()
      .then((p) => {
        if (!active) return
        if (p && p.role === 'user') {
          // Students must never use the admin portal.
          void authService.signOut().catch(() => undefined)
          setProfile(null)
        } else {
          setProfile(p)
        }
      })
      .catch((err: unknown) => {
        if (!active) return
        setProfile(null)
        const code = (err as { code?: string }).code
        if (code === 'missing_env') setConfigError(errorMessage(err))
      })
      .finally(() => {
        if (active) setLoading(false)
      })

    let unsubscribe: (() => void) | undefined
    try {
      unsubscribe = authService.onAuthStateChange((event) => {
        if (event === 'SIGNED_OUT') setProfile(null)
      })
    } catch {
      // .env missing: the error is already shown through configError
    }

    return () => {
      active = false
      unsubscribe?.()
    }
  }, [])

  const signIn = useCallback(async (email: string, password: string) => {
    const p = await authService.signInAdmin(email, password)
    setProfile(p)
    return p
  }, [])

  const signOut = useCallback(async () => {
    try {
      await authService.signOut()
    } finally {
      setProfile(null)
    }
  }, [])

  const refreshProfile = useCallback(async () => {
    const p = await authService.refreshSessionAndProfile()
    setProfile(p)
  }, [])

  const value = useMemo<AuthState>(
    () => ({ profile, loading, configError, signIn, signOut, refreshProfile }),
    [profile, loading, configError, signIn, signOut, refreshProfile],
  )

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}
