import { createRouter, createWebHistory } from 'vue-router'
import { routes } from 'vue-router/auto-routes'
import { useAuthStore } from '@theatre/shared/auth'
import { Roles } from '@theatre/shared/types'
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
    /* page displays connectivity errors */
  }
  if (to.path !== '/login' && !auth.isLoggedIn)
    return { path: '/login', query: { redirect: to.fullPath } }
  if (
    !['/login', '/403'].includes(to.path) &&
    auth.user &&
    ![Roles.STAFF, Roles.ADMIN].includes(auth.user.role as typeof Roles.STAFF | typeof Roles.ADMIN)
  )
    return '/403'
  if (
    to.path === '/login' &&
    auth.user &&
    [Roles.STAFF, Roles.ADMIN].includes(auth.user.role as typeof Roles.STAFF | typeof Roles.ADMIN)
  )
    return '/'
  return true
})
export default router
