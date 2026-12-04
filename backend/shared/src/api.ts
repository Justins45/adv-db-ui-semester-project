import axios from 'axios'

export const api = axios.create({
  baseURL: import.meta.env.VITE_API_BASE_URL || 'http://localhost:5045/api',
  withCredentials: false,
  headers: { 'Content-Type': 'application/json' },
})

api.interceptors.response.use((response) => response, (error: unknown) => {
  if (axios.isAxiosError(error)) {
    const status = error.response?.status
    const path = error.config?.url || ''
    if (status === 401 && !path.endsWith('/auth/me')) {
      sessionStorage.removeItem('theatre.jwt')
      window.dispatchEvent(new CustomEvent('theatre:unauthorized'))
    } else if (status === 403) window.dispatchEvent(new CustomEvent('theatre:forbidden'))
  }
  return Promise.reject(error)
})

api.interceptors.request.use((config) => {
  const token = sessionStorage.getItem('theatre.jwt')
  if (token) config.headers.Authorization = `Bearer ${token}`
  return config
})

export function problemMessage(error: unknown): string {
  if (axios.isAxiosError(error)) {
    const data = error.response?.data as { detail?: string; title?: string } | undefined
    return data?.detail || data?.title || error.message || 'The request could not be completed.'
  }
  return error instanceof Error ? error.message : 'The request could not be completed.'
}
