import { createContext, useContext } from 'react'
import type { Profile } from '../../Database'

export interface AuthState {
  /** The logged-in admin / super admin, or null when signed out. */
  profile: Profile | null
  /** True while we check whether a saved session exists. */
  loading: boolean
  /** Set when VITE_SUPABASE_URL / VITE_SUPABASE_ANON_KEY are missing. */
  configError: string | null
  signIn: (email: string, password: string) => Promise<Profile>
  signOut: () => Promise<void>
  refreshProfile: () => Promise<void>
}

export const AuthContext = createContext<AuthState | null>(null)

export function useAuth(): AuthState {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error('useAuth must be used inside <AuthProvider>')
  return ctx
}

/** For pages that are only shown after login. */
export function useProfile(): Profile {
  const { profile } = useAuth()
  if (!profile) throw new Error('useProfile used while signed out')
  return profile
}
