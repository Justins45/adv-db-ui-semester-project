import { defineStore } from 'pinia'
import { api } from './api'
import type { User } from './types'

export const useAuthStore = defineStore('auth', {
  state: () => ({ user: null as User | null, loading: false, loaded: false }),
  getters: { isLoggedIn: (state) => state.user !== null },
  actions: {
    async load() {
      if (this.loaded || this.loading) return
      this.loading = true
      try {
        const { data } = await api.get<User>('/auth/me')
        this.user = data
      } catch (error: unknown) {
        if ((error as { response?: { status?: number } })?.response?.status === 401) {
          this.user = null
          sessionStorage.removeItem('theatre.jwt')
        } else throw error
      } finally { this.loading = false; this.loaded = true }
    },
    async login(email: string, password: string) {
      const { data } = await api.post<{ token: string }>('/auth/login', { email, password })
      sessionStorage.setItem('theatre.jwt', data.token)
      this.loaded = false
      await this.load()
    },
    async logout() {
      sessionStorage.removeItem('theatre.jwt')
      this.user = null
      this.loaded = true
    },
  },
})
