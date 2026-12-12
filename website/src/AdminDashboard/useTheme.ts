import { useCallback, useEffect, useState } from 'react'

type Mode = 'light' | 'dark'
const KEY = 'adminTheme'

function systemMode(): Mode {
  return window.matchMedia?.('(prefers-color-scheme: dark)').matches ? 'dark' : 'light'
}

function initialMode(): Mode {
  try {
    const saved = localStorage.getItem(KEY)
    if (saved === 'light' || saved === 'dark') return saved
  } catch {
    // storage can be blocked; fall back to the system setting
  }
  return systemMode()
}

/** Light / dark switch. Starts from your computer's setting and remembers your choice. */
export function useTheme() {
  const [mode, setMode] = useState<Mode>(initialMode)

  useEffect(() => {
    document.documentElement.dataset.theme = mode
  }, [mode])

  const toggle = useCallback(() => {
    setMode((m) => {
      const next: Mode = m === 'dark' ? 'light' : 'dark'
      try {
        localStorage.setItem(KEY, next)
      } catch {
        // ignore
      }
      return next
    })
  }, [])

  return { mode, toggle }
}
