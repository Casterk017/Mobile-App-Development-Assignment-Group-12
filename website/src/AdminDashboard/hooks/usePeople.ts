import { getPeople } from '../api'
import type { Person } from '../api'
import { shortId } from '../format'
import { useAsync } from './useAsync'

/** Looks up display names for a list of profile IDs. */
export function usePeople(ids: ReadonlyArray<string | null | undefined>): Record<string, Person> {
  const unique = [...new Set(ids.filter((id): id is string => Boolean(id)))].sort()
  const key = unique.join(',')
  const { data } = useAsync(
    () => (key ? getPeople(key.split(',')) : Promise.resolve({} as Record<string, Person>)),
    [key],
  )
  return data ?? {}
}

/** "Alex Tan" if we know the person, otherwise "User 3F2A9C1D". */
export function personLabel(
  people: Record<string, Person>,
  id: string | null | undefined,
  fallback = 'User',
): string {
  if (!id) return 'Deleted user'
  const person = people[id]
  return person ? person.name || person.alias : `${fallback} ${shortId(id)}`
}
