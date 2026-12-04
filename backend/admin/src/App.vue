<script setup lang="ts">
import { RouterLink, RouterView, useRoute, useRouter } from 'vue-router'
import { useAuthStore } from '@theatre/shared/auth'
const auth = useAuthStore()
const router = useRouter()
const route = useRoute()
async function logout() {
  await auth.logout()
  await router.push('/login')
}
</script>
<template>
  <div class="theme-admin admin-shell">
    <aside v-if="route.path !== '/login'" class="sidebar">
      <RouterLink class="brand" to="/">THEATRE <span>ADMIN</span></RouterLink>
      <nav aria-label="Administration">
        <RouterLink to="/event">Events</RouterLink
        ><RouterLink to="/promotion">Promotion codes</RouterLink
        ><RouterLink to="/genre">Genres</RouterLink><RouterLink to="/patron">Patrons</RouterLink
        ><RouterLink to="/review">Reviews</RouterLink
        ><RouterLink to="/setup">Venue setup</RouterLink>
      </nav>
      <div class="sidebar-user">
        <span>{{ auth.user?.email }}</span
        ><button @click="logout">Log out</button>
      </div>
    </aside>
    <main id="main-content"><RouterView /></main>
  </div>
</template>
<style>
@import './style.css';
</style>
