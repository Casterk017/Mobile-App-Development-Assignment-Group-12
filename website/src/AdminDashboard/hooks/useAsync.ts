import { useCallback, useEffect, useRef, useState } from 'react'
import { errorMessage } from '../format'

interface Result<T> {
  key: string
  data?: T
  error?: string
}

/**
 * Runs an async function and gives you { data, error, loading, reload }.
 * It runs again whenever a value in `deps` changes (keep deps to simple
 * strings / numbers / booleans). Old data stays visible while reloading.
 */
export function useAsync<T>(task: () => Promise<T>, deps: readonly unknown[]) {
  const [result, setResult] = useState<Result<T> | null>(null)
  const [tick, setTick] = useState(0)
  const taskRef = useRef(task)

  useEffect(() => {
    taskRef.current = task
  })

  const key = `${JSON.stringify(deps)}#${tick}`

  useEffect(() => {
    let cancelled = false
    taskRef.current().then(
      (data) => {
        if (!cancelled) setResult({ key, data })
      },
      (err: unknown) => {
        if (!cancelled) setResult({ key, error: errorMessage(err) })
      },
    )
    return () => {
      cancelled = true
    }
  }, [key])

  const reload = useCallback(() => setTick((t) => t + 1), [])
  const current = result?.key === key

  return {
    data: result?.data ?? null,
    error: current ? (result?.error ?? null) : null,
    loading: !current,
    reload,
  }
}
