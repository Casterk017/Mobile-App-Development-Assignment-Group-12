import { useProfile } from '../auth/auth'
import AdminOverview from './AdminOverview'
import SuperOverview from './SuperOverview'

/** Picks the overview that matches the logged-in role. */
export default function OverviewSwitch() {
  const profile = useProfile()
  return profile.role === 'super_admin' ? <SuperOverview /> : <AdminOverview />
}
