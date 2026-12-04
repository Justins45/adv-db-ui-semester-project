<script setup lang="ts">
import { computed } from 'vue'
import { RouterLink, RouterView, useRoute, useRouter } from 'vue-router'
import { useAuthStore } from '@theatre/shared/auth'

const route = useRoute()
const router = useRouter()
const auth = useAuthStore()
const minimal = computed(() => route.path === '/login' || route.path === '/register')
async function logout() {
  await auth.logout()
  await router.push('/')
}
</script>

<template>
  <div class="theme-patron app-shell">
    <header class="site-header">
      <RouterLink class="brand" to="/">STAGE<span>LIGHT</span></RouterLink>
      <nav aria-label="Main navigation">
        <RouterLink to="/">What's on</RouterLink><RouterLink to="/review">Reviews</RouterLink>
      </nav>
      <div class="header-actions">
        <RouterLink v-if="auth.user" to="/account">{{ auth.user.firstName }}</RouterLink>
        <button v-if="auth.user" class="text-button" @click="logout">Log out</button>
        <RouterLink v-else to="/login">Log in</RouterLink>
        <RouterLink class="cart-link" to="/cart" aria-label="Cart">Cart</RouterLink>
      </div>
    </header>
    <main id="main-content"><RouterView /></main>
    <footer v-if="!minimal">
      <p>Discover live theatre with StageLight.</p>
      <p>Event details and ticket availability are provided by the theatre.</p>
    </footer>
  </div>
</template>

<style>
@import './style.css';
</style>
