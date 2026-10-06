import { useCallback, useEffect, useRef, useState } from 'react'
import { api, errorMessage } from './api'

/** Loads a GET endpoint, re-fetching when the path changes; optional polling. */
export function useApi<T>(path: string | null, opts: { pollMs?: number } = {}) {
  const [data, setData] = useState<T | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [loading, setLoading] = useState(!!path)
  const controller = useRef<AbortController | null>(null)

  const load = useCallback(async (silent = false) => {
    if (!path) return
    controller.current?.abort()
    const c = new AbortController()
    controller.current = c
    if (!silent) setLoading(true)
    try {
      const res = await api<T>(path, { signal: c.signal })
      if (!c.signal.aborted) {
        setData(res)
        setError(null)
      }
    } catch (e) {
      if (!c.signal.aborted) setError(errorMessage(e))
    } finally {
      if (!c.signal.aborted) setLoading(false)
    }
  }, [path])

  useEffect(() => {
    void load()
    return () => controller.current?.abort()
  }, [load])

  useEffect(() => {
    if (!opts.pollMs) return
    const id = setInterval(() => {
      if (document.visibilityState === 'visible') void load(true)
    }, opts.pollMs)
    return () => clearInterval(id)
  }, [load, opts.pollMs])

  return { data, error, loading, reload: load, setData }
}
