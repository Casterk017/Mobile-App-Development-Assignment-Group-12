/** Where each kind of account lands after login. */
export function homeFor(role: string | undefined): string {
  if (role === 'super_admin') return '/superadmin'
  if (role === 'admin') return '/admin'
  return '/login'
}
