import { createRouter, createWebHistory } from 'vue-router'
import { routes } from 'vue-router/auto-routes'
import { useAuthStore } from '@theatre/shared/auth'
import { pinia } from '../stores'

const router = createRouter({ history: createWebHistory(import.meta.env.BASE_URL), routes })
window.addEventListener('theatre:unauthorized', () => {
  void useAuthStore(pinia).logout()
  if (router.currentRoute.value.path !== '/login')
    void router.push({ path: '/login', query: { redirect: router.currentRoute.value.fullPath } })
})
window.addEventListener('theatre:forbidden', () => {
  void router.push('/403')
})

router.beforeEach(async (to) => {
  const auth = useAuthStore(pinia)
  try {
    await auth.load()
  } catch {
    /* transient /me failures are handled by the page */
  }
  const protectedPath = ['/cart', '/checkout', '/account', '/review'].some(
    (path) => to.path === path || to.path.startsWith(`${path}/`),
  )
  if (protectedPath && !auth.isLoggedIn) return { path: '/login', query: { redirect: to.fullPath } }
  if ((to.path === '/login' || to.path === '/register') && auth.isLoggedIn) return '/'
  return true
})

export default router
