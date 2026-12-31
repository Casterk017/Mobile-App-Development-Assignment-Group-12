// =============================================================================
// api.ts  -  the ONLY place in AdminDashboard that goes beyond the leader's
// wrapper functions in ../Database.
//
// Some features of the dashboard need functions that Casterk017 has not written
// yet (delete a report, change my name/password, look up names, ...).
// For each one we do this:
//   1. If the leader's wrapper exists  -> call it.
//   2. Otherwise                        -> use a TEMP-SHIM so you can test now.
// When the leader adds the wrapper, the shim is skipped automatically.
// Later you can delete the TEMP-SHIM part of each function.
// =============================================================================
import {
  DatabaseException,
  authService,
  chatService,
  getSupabaseClient,
  reportService,
} from '../Database'
import type { AdminDepartment, ChatChannel, IncidentReport, Profile, UserRole } from '../Database'

export interface Person {
  id: string
  name: string
  alias: string
  email: string
  role: UserRole
  department: AdminDepartment | null
  avatarUrl: string | null
}

function toException(err: unknown, code: string): DatabaseException {
  if (err instanceof DatabaseException) return err
  const message =
    typeof err === 'object' && err !== null && 'message' in err
      ? String((err as { message: unknown }).message)
      : 'Unexpected error.'
  return new DatabaseException(code, message, err)
}

/** Returns namespace[name] if the leader has added it, otherwise undefined. */
function optionalFn<F>(namespace: object, name: string): F | undefined {
  const candidate = (namespace as Record<string, unknown>)[name]
  return typeof candidate === 'function' ? (candidate as F) : undefined
}

function personFromProfile(p: Profile): Person {
  return {
    id: p.id,
    name: p.displayName,
    alias: p.publicAlias,
    email: p.email,
    role: p.role,
    department: p.department,
    avatarUrl: p.avatarUrl,
  }
}

function personFromRow(row: Record<string, unknown>): Person {
  return {
    id: String(row.id),
    name: String(row.display_name ?? ''),
    alias: String(row.public_alias ?? ''),
    email: String(row.email ?? ''),
    role: row.role as UserRole,
    department: (row.department as AdminDepartment | null) ?? null,
    avatarUrl: row.avatar_url ? String(row.avatar_url) : null,
  }
}

// ---- 1. Delete a report (Super Admin) ---------------------------------------
export async function deleteReport(reportId: string): Promise<void> {
  const wrapper = optionalFn<(id: string) => Promise<void>>(reportService, 'deleteReport')
  if (wrapper) return wrapper(reportId)

  // TEMP-SHIM: remove when reportService.deleteReport exists
  const { data, error } = await getSupabaseClient()
    .from('reports')
    .delete()
    .eq('id', reportId)
    .select('id')
  if (error) throw toException(error, 'delete_report_failed')
  if (!data || data.length === 0) {
    throw new DatabaseException(
      'delete_report_denied',
      'The report was not deleted (it may not exist, or you do not have permission).',
    )
  }
}

// ---- 2. Change my own name / alias ------------------------------------------
export async function updateMyProfile(
  profileId: string,
  input: { displayName: string; publicAlias: string },
): Promise<void> {
  const wrapper = optionalFn<(input: { displayName: string; publicAlias: string }) => Promise<unknown>>(
    authService,
    'updateMyProfile',
  )
  if (wrapper) {
    await wrapper(input)
    return
  }

  // TEMP-SHIM: remove when authService.updateMyProfile exists
  const { data, error } = await getSupabaseClient()
    .from('profiles')
    .update({
      display_name: input.displayName.trim(),
      public_alias: input.publicAlias.trim(),
    })
    .eq('id', profileId)
    .select('id')
  if (error) throw toException(error, 'update_profile_failed')
  if (!data || data.length === 0) {
    throw new DatabaseException('update_profile_denied', 'Your profile could not be updated.')
  }
}

// ---- 3. Change my own password ----------------------------------------------
export async function changeMyPassword(newPassword: string): Promise<void> {
  const wrapper = optionalFn<(password: string) => Promise<void>>(authService, 'changeMyPassword')
  if (wrapper) return wrapper(newPassword)

  // TEMP-SHIM: remove when authService.changeMyPassword exists
  const { error } = await getSupabaseClient().auth.updateUser({ password: newPassword })
  if (error) throw toException(error, 'change_password_failed')
}

// ---- 4. Look up people (names for report IDs / chat) -------------------------
const peopleCache = new Map<string, Person>()

export async function getPeople(ids: string[]): Promise<Record<string, Person>> {
  const wanted = [...new Set(ids.filter(Boolean))]
  const missing = wanted.filter((id) => !peopleCache.has(id))

  if (missing.length > 0) {
    const wrapper = optionalFn<(ids: string[]) => Promise<Profile[]>>(authService, 'getProfilesByIds')
    if (wrapper) {
      for (const p of await wrapper(missing)) peopleCache.set(p.id, personFromProfile(p))
    } else {
      // TEMP-SHIM: remove when authService.getProfilesByIds exists
      const { data, error } = await getSupabaseClient().from('profiles').select('*').in('id', missing)
      if (error) throw toException(error, 'fetch_people_failed')
      for (const row of (data ?? []) as Record<string, unknown>[]) {
        const person = personFromRow(row)
        peopleCache.set(person.id, person)
      }
    }
  }

  const result: Record<string, Person> = {}
  for (const id of wanted) {
    const person = peopleCache.get(id)
    if (person) result[id] = person
  }
  return result
}

export function clearPeopleCache(): void {
  peopleCache.clear()
}

// ---- 5. Staff directory (to start an Admin <-> Super Admin chat) -------------
export async function listStaff(): Promise<Person[]> {
  const wrapper = optionalFn<() => Promise<Profile[]>>(authService, 'listStaffProfiles')
  if (wrapper) return (await wrapper()).map(personFromProfile)

  // TEMP-SHIM: remove when authService.listStaffProfiles exists
  const { data, error } = await getSupabaseClient()
    .from('profiles')
    .select('*')
    .in('role', ['admin', 'super_admin'])
  if (error) throw toException(error, 'fetch_staff_failed')
  return ((data ?? []) as Record<string, unknown>[]).map(personFromRow)
}

// ---- 6. Who is in a staff chat? ----------------------------------------------
export async function getChannelPeers(channelIds: string[]): Promise<Record<string, string[]>> {
  if (channelIds.length === 0) return {}
  const wrapper = optionalFn<(ids: string[]) => Promise<Record<string, string[]>>>(
    chatService,
    'getChannelMemberIds',
  )
  if (wrapper) return wrapper(channelIds)

  // TEMP-SHIM: remove when chatService.getChannelMemberIds exists
  const { data, error } = await getSupabaseClient()
    .from('chat_channel_members')
    .select('channel_id, profile_id')
    .in('channel_id', channelIds)
  if (error) throw toException(error, 'fetch_channel_members_failed')
  const result: Record<string, string[]> = {}
  for (const row of (data ?? []) as Record<string, unknown>[]) {
    const channelId = String(row.channel_id)
    ;(result[channelId] ??= []).push(String(row.profile_id))
  }
  return result
}

// ---- 7. Students you can start a chat with ------------------------------------
// The database rules decide who you can see: the Super Admin sees every student,
// an admin sees the students who reported to (or already chat with) their department.
export async function listStudents(): Promise<Person[]> {
  const wrapper = optionalFn<() => Promise<Profile[]>>(authService, 'listStudentProfiles')
  if (wrapper) return (await wrapper()).map(personFromProfile)

  // TEMP-SHIM: remove when authService.listStudentProfiles exists.
  // 1) Preferred: a database function that lists every student (see the .sql file).
  const listed = await getSupabaseClient().rpc('list_students_for_chat')
  if (!listed.error) return ((listed.data ?? []) as Record<string, unknown>[]).map(personFromRow)

  // 2) Fallback: read the profiles table. The database rules then only show an
  //    admin the students who reported to (or already chat with) their department.
  const { data, error } = await getSupabaseClient().from('profiles').select('*').eq('role', 'user')
  if (error) throw toException(error, 'fetch_students_failed')
  return ((data ?? []) as Record<string, unknown>[]).map(personFromRow)
}

// ---- 8. Start (or open) a chat with one student -------------------------------
export async function openStudentChat(
  studentId: string,
  department: AdminDepartment,
): Promise<ChatChannel> {
  const wrapper = optionalFn<(studentId: string, department: AdminDepartment) => Promise<ChatChannel>>(
    chatService,
    'getOrCreateStudentChannel',
  )
  if (wrapper) return wrapper(studentId, department)

  // TEMP-SHIM: remove when chatService.getOrCreateStudentChannel exists
  const { data, error } = await getSupabaseClient().rpc('get_or_create_student_chat', {
    p_student_id: studentId,
    p_department: department,
  })
  if (error) {
    if (error.code === 'PGRST202' || /could not find the function/i.test(error.message)) {
      throw new DatabaseException(
        'student_chat_function_missing',
        'Starting a chat with a student needs a database function that has not been added yet. Ask Casterk017 to run the SQL file 202612110001_staff_start_student_chat.sql.',
      )
    }
    throw toException(error, 'open_student_chat_failed')
  }
  const row = data as Record<string, unknown>
  return {
    id: String(row.id),
    type: row.type as ChatChannel['type'],
    name: row.name ? String(row.name) : null,
    department: (row.department as AdminDepartment | null) ?? null,
    studentId: row.student_id ? String(row.student_id) : null,
    createdAt: String(row.created_at),
  }
}

// ---- Helper: load many reports (used for account details) ---------------------
export async function loadAllReports(max = 500): Promise<IncidentReport[]> {
  const all: IncidentReport[] = []
  const pageSize = 100
  for (let offset = 0; offset < max; offset += pageSize) {
    const page = await reportService.getReports({ limit: pageSize, offset })
    all.push(...page.items)
    if (!page.hasMore) break
  }
  return all
}