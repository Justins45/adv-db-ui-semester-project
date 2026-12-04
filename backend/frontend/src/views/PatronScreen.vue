<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import { useRoute, useRouter, RouterLink } from 'vue-router'
import { api, problemMessage } from '@theatre/shared/api'
import { useAuthStore } from '@theatre/shared/auth'
import { SeatStatuses } from '@theatre/shared/types'
import type {
  EventSummary,
  EventDetail,
  Genre,
  Performance,
  PerformanceSeat,
  Hold,
  Order,
  User,
  Review,
} from '@theatre/shared/types'

const route = useRoute()
const router = useRouter()
const auth = useAuthStore()
const error = ref('')
const busy = ref(false)
const notice = ref('')
const events = ref<EventSummary[]>([])
const genres = ref<Genre[]>([])
const event = ref<EventDetail | null>(null)
const seats = ref<PerformanceSeat[]>([])
const selected = ref<number[]>([])
const hold = ref<Hold | null>(null)
const selectedPerformance = ref<Performance | null>(null)
const now = ref(Date.now())
const expiredEventId = ref<number | null>(null)
const expiredPerformanceId = ref<number | null>(null)
const order = ref<Order | null>(null)
const orders = ref<Order[]>([])
const reviews = ref<Review[]>([])
const user = ref<User | null>(null)
const eventImage = ref('')
const preferences = ref('{}')
const search = ref('')
const genre = ref('')
const filteredEvents = computed(() => events.value)
const title = computed(() =>
  route.path === '/'
    ? 'Stories worth stepping out for.'
    : route.path.startsWith('/event/')
      ? event.value?.title || 'Event details'
      : route.path.startsWith('/account/tickets')
        ? 'My tickets'
        : route.path.startsWith('/account/payments')
          ? 'Payment history'
          : route.path.startsWith('/account')
            ? 'My account'
            : route.path === '/cart'
              ? 'Your cart'
              : route.path === '/checkout'
                ? 'Checkout'
                : route.path.includes('confirmation')
                  ? 'Booking confirmation'
                  : route.path === '/review'
                    ? 'Reviews'
                    : route.path === '/login'
                      ? 'Welcome back'
                      : route.path === '/register'
                        ? 'Create your account'
                        : route.path.includes('password-reset')
                          ? 'Reset password'
                          : 'Page not found',
)
const eventId = computed(() => Number(route.params.eventId))
const performanceId = computed(() => Number(route.params.performanceId))
const currency = (value: number) =>
  new Intl.NumberFormat('en-CA', { style: 'currency', currency: 'CAD' }).format(value)
const date = (value: string) =>
  new Intl.DateTimeFormat('en-CA', { dateStyle: 'medium', timeStyle: 'short' }).format(
    new Date(value),
  )
const remaining = computed(() =>
  hold.value
    ? Math.max(0, Math.floor((new Date(hold.value.heldUntil).getTime() - now.value) / 1000))
    : 0,
)
const countdown = computed(
  () =>
    `${String(Math.floor(remaining.value / 60)).padStart(2, '0')}:${String(remaining.value % 60).padStart(2, '0')}`,
)
const isHome = computed(() => route.path === '/')
const isEvent = computed(() => route.path.startsWith('/event/') && !route.path.includes('/seating'))
const isSeatPage = computed(() => route.path.endsWith('/seating'))
const isAccount = computed(() => route.path.startsWith('/account'))
const unavailable = (status: string) => status !== SeatStatuses.AVAILABLE
const seatName = (seatId: number) => {
  const seat = seats.value.find((item) => item.seatId === seatId)
  return seat
    ? `Row ${seat.row}, Seat ${seat.seatNumber} · ${currency(seat.price)}`
    : `Seat ${seatId}`
}

async function load() {
  error.value = ''
  notice.value = ''
  busy.value = true
  try {
    if (isHome.value) {
      const [ev, ge] = await Promise.all([
        api.get<EventSummary[]>('/events', {
          params: {
            page: 1,
            pageSize: 20,
            ...(search.value ? { search: search.value } : {}),
            ...(genre.value ? { genreId: Number(genre.value) } : {}),
          },
        }),
        api.get<Genre[]>('/genres'),
      ])
      events.value = ev.data
      genres.value = ge.data
    } else if (isEvent.value) {
      event.value = (await api.get<EventDetail>(`/events/${eventId.value}`)).data
      if (eventImage.value) URL.revokeObjectURL(eventImage.value)
      eventImage.value = ''
      try {
        const image = await api.get<Blob>(`/events/${eventId.value}/image`, {
          responseType: 'blob',
        })
        eventImage.value = URL.createObjectURL(image.data)
      } catch {
        /* event images are optional */
      }
    } else if (isSeatPage.value) {
      const [performance, list] = await Promise.all([
        api.get<Performance>(`/performances/${performanceId.value}`),
        api.get<PerformanceSeat[]>(`/performances/${performanceId.value}/seats`),
      ])
      selectedPerformance.value = performance.data
      seats.value = list.data
    } else if (route.path === '/cart' || route.path === '/checkout') {
      const response = await api.get<Hold>('/holds/current')
      hold.value = response.status === 204 ? null : response.data
    } else if (route.path.includes('/confirmation/'))
      order.value = (await api.get<Order>(`/orders/${route.params.orderId}`)).data
    else if (isAccount.value) {
      user.value = (await api.get<User>('/auth/me')).data
      if (route.path === '/account') {
        const prefs = await api.get('/patrons/me/preferences')
        preferences.value = JSON.stringify(prefs.data, null, 2)
      }
      if (route.path.endsWith('/tickets') || route.path.endsWith('/payments'))
        orders.value = (await api.get<Order[]>('/orders')).data
    } else if (route.path === '/review') reviews.value = (await api.get<Review[]>('/reviews')).data
    else if (route.path === '/403') error.value = 'You do not have permission to view this page.'
    else if (route.path === '/error') error.value = 'The service is unavailable. Please try again.'
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
watch(() => route.fullPath, load)
watch([search, genre], () => {
  if (isHome.value) void load()
})
onMounted(load)
const timer = window.setInterval(() => {
  now.value = Date.now()
  if (hold.value && remaining.value === 0) {
    const performance = hold.value.performanceId
    hold.value = null
    notice.value = 'Your seat hold has ended. The seats were released.'
    void findEventForPerformance(performance)
  }
}, 1000)
onUnmounted(() => {
  window.clearInterval(timer)
  if (eventImage.value) URL.revokeObjectURL(eventImage.value)
})
function findEventForPerformance(id: number) {
  expiredPerformanceId.value = id
  api
    .get<{ eventId: number }>(`/performances/${id}`)
    .then(({ data }) => {
      expiredEventId.value = data.eventId
    })
    .catch(() => {
      expiredEventId.value = null
    })
}

async function addHold() {
  if (!selected.value.length) {
    error.value = 'Choose at least one available seat.'
    return
  }
  busy.value = true
  error.value = ''
  try {
    hold.value = (
      await api.post<Hold>(`/performances/${performanceId.value}/holds`, {
        seatIds: selected.value,
      })
    ).data
    await router.push('/cart')
  } catch (e) {
    error.value =
      (e as { response?: { status?: number } })?.response?.status === 409
        ? 'Those seats were just taken. Refresh the seat map and choose again.'
        : problemMessage(e)
    await load()
    selected.value = selected.value.filter((seatId) =>
      seats.value.some((seat) => seat.seatId === seatId && seat.status === SeatStatuses.AVAILABLE),
    )
  } finally {
    busy.value = false
  }
}
async function removeHold() {
  if (!hold.value) return
  busy.value = true
  try {
    await api.delete(`/holds/${hold.value.id}`)
    hold.value = null
    notice.value = 'Your seat hold was released.'
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
async function recoverTakenSeats() {
  if (hold.value) await removeHold()
  if (expiredEventId.value && expiredPerformanceId.value)
    await router.push(
      `/event/${expiredEventId.value}/performance/${expiredPerformanceId.value}/seating`,
    )
}
const loginForm = ref({ email: '', password: '' })
const registerForm = ref({ firstName: '', lastName: '', email: '', phone: '', password: '' })
async function login() {
  busy.value = true
  error.value = ''
  try {
    await auth.login(loginForm.value.email, loginForm.value.password)
    await router.replace(String(route.query.redirect || '/'))
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
async function register() {
  busy.value = true
  error.value = ''
  try {
    console.log(registerForm)
    await api.post('/auth/register', registerForm.value)
    notice.value = 'Account created. Sign in to continue.'
    await router.push('/login')
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
const cardNumber = ref('')
const promoCode = ref('')
async function checkout() {
  const digits = cardNumber.value.replace(/\D/g, '')
  const expectedLength = digits.startsWith('34') || digits.startsWith('37') ? 15 : 16
  if (digits.length !== expectedLength) {
    error.value = `Enter a ${expectedLength}-digit card number.`
    return
  }
  busy.value = true
  error.value = ''
  try {
    const created = (
      await api.post<Order>(
        '/orders',
        {
          method: 'CREDIT_CARD',
          cardNumber: cardNumber.value,
          ...(promoCode.value.trim() ? { promoCode: promoCode.value.trim() } : {}),
        },
        { headers: { 'Idempotency-Key': crypto.randomUUID() } },
      )
    ).data
    cardNumber.value = ''
    await router.push(`/checkout/confirmation/${created.id}`)
  } catch (e) {
    const status = (e as { response?: { status?: number } })?.response?.status
    if (status === 402) {
      error.value = `Payment declined for the card ending in ${digits.slice(-4)}. You have not been charged. Your hold remains active while it is valid. Try again with a different card.`
      cardNumber.value = ''
    } else if (status === 409) {
      error.value = 'Those seats were just taken. Choose new seats before checking out again.'
      if (hold.value) void findEventForPerformance(hold.value.performanceId)
    } else error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
async function joinEmailList() {
  busy.value = true
  try {
    await api.post('/account/email-list')
    notice.value = 'You joined the email list.'
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
async function leaveEmailList() {
  busy.value = true
  try {
    await api.delete('/account/email-list')
    notice.value = 'You left the email list.'
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
const reviewForm = ref({ venueId: '', title: '', body: '', rating: 5 })
async function submitReview() {
  busy.value = true
  try {
    await api.post('/reviews', {
      ...reviewForm.value,
      venueId: Number(reviewForm.value.venueId),
      rating: Number(reviewForm.value.rating),
    })
    notice.value = 'Your review was submitted.'
    reviews.value = (await api.get<Review[]>('/reviews')).data
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
const resetForm = ref({ email: '', token: '', newPassword: '' })
async function requestReset() {
  busy.value = true
  try {
    await api.post('/auth/password-reset/request', { email: resetForm.value.email })
    notice.value = 'If the account exists, reset instructions were sent.'
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
async function confirmReset() {
  busy.value = true
  try {
    await api.post('/auth/password-reset/confirm', resetForm.value)
    notice.value = 'Password updated. You can sign in.'
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
async function savePreferences() {
  busy.value = true
  try {
    await api.patch('/patrons/me/preferences', JSON.parse(preferences.value))
    notice.value = 'Preferences saved.'
  } catch (e) {
    error.value = e instanceof SyntaxError ? 'Preferences must be valid JSON.' : problemMessage(e)
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <div class="page-head">
    <h1>{{ title }}</h1>
    <p v-if="isHome">Explore events and their scheduled performances.</p>
  </div>
  <div v-if="error" class="notice error" role="alert">
    {{ error }}
    <button v-if="!error.includes('Those seats were just taken')" class="text-button" @click="load">
      Retry</button
    ><button
      v-if="
        route.path === '/checkout' &&
        error.includes('Those seats were just taken') &&
        expiredEventId
      "
      class="text-button"
      @click="recoverTakenSeats"
    >
      Release hold and choose seats
    </button>
  </div>
  <div v-if="notice" class="notice success" role="status">{{ notice }}</div>
  <p v-if="busy" class="muted" aria-live="polite">Loading…</p>

  <section v-if="isHome" class="stack">
    <div class="row">
      <label class="field"
        >Search productions<input
          v-model="search"
          type="search"
          placeholder="Search events" /></label
      ><label class="field"
        >Genre<select v-model="genre">
          <option value="">All genres</option>
          <option v-for="item in genres" :key="item.id" :value="item.id">{{ item.name }}</option>
        </select></label
      >
    </div>
    <p v-if="!filteredEvents.length" class="card">No upcoming productions.</p>
    <div class="grid">
      <article v-for="item in filteredEvents" :key="item.id" class="card stack">
        <RouterLink :to="`/event/${item.id}`" class="poster">{{ item.title }}</RouterLink>
        <div>
          <p class="muted">{{ item.genres.join(' · ') }}</p>
          <h2>{{ item.title }}</h2>
          <p>{{ item.description }}</p>
          <p class="muted">{{ date(item.liveDate) }}</p>
          <RouterLink class="button" :to="`/event/${item.id}`">View event →</RouterLink>
        </div>
      </article>
    </div>
  </section>
  <section v-else-if="isEvent && event" class="split">
    <div class="stack">
      <img v-if="eventImage" class="event-image" :src="eventImage" :alt="event.title" />
      <div v-else class="poster">{{ event.title }}</div>
      <p>{{ event.description }}</p>
      <p class="muted">{{ event.genres.join(' · ') }}</p>
      <h2>Performances</h2>
      <ul>
        <li v-for="show in event.performances" :key="show.id">
          <RouterLink :to="`/event/${event.id}/performance/${show.id}/seating`"
            >{{ date(show.dateTime) }} · {{ show.status }}</RouterLink
          >
        </li>
      </ul>
    </div>
    <aside class="card stack">
      <h2>Choose a performance</h2>
      <RouterLink
        v-for="show in event.performances"
        :key="show.id"
        class="button secondary"
        :to="`/event/${event.id}/performance/${show.id}/seating`"
        >{{ date(show.dateTime) }}</RouterLink
      >
      <p v-if="!event.performances.length" class="muted">No performances are listed.</p>
    </aside>
  </section>
  <section v-else-if="isSeatPage" class="split">
    <div class="card stack">
      <p class="muted">
        Performance {{ performanceId }} · Stage {{ selectedPerformance?.stageId ?? '—' }} ·
        {{ selectedPerformance ? date(selectedPerformance.dateTime) : '' }} ·
        {{ selectedPerformance?.status }}
      </p>
      <div class="seat-grid" role="grid" aria-label="Performance seats">
        <button
          v-for="seat in seats"
          :key="seat.id"
          class="seat"
          role="gridcell"
          :disabled="unavailable(seat.status)"
          :aria-pressed="selected.includes(seat.seatId)"
          :aria-label="`Row ${seat.row}, Seat ${seat.seatNumber}, ${currency(seat.price)}, ${unavailable(seat.status) ? 'unavailable' : selected.includes(seat.seatId) ? 'selected' : 'available'}`"
          @click="
            selected.includes(seat.seatId)
              ? selected.splice(selected.indexOf(seat.seatId), 1)
              : selected.push(seat.seatId)
          "
        >
          {{ seat.seatNumber }}
        </button>
      </div>
      <p>Available seats · Selected seats · Unavailable seats</p>
    </div>
    <aside class="card stack">
      <h2>Your seats</h2>
      <p>{{ selected.length }} selected</p>
      <ul>
        <li v-for="seatId in selected" :key="seatId">{{ seatName(seatId) }}</li>
      </ul>
      <button class="button" :disabled="busy || !selected.length" @click="addHold">
        Add to cart
      </button>
    </aside>
  </section>
  <section v-else-if="route.path === '/cart'" class="split">
    <div class="card stack">
      <h2>Current seat hold</h2>
      <template v-if="hold"
        ><p>Performance {{ hold.performanceId }}</p>
        <p role="timer" aria-label="Seat hold time remaining">
          Seats held for {{ countdown }} · until {{ date(hold.heldUntil) }}
        </p>
        <ul>
          <li v-for="seat in hold.seats" :key="seat.performanceSeatId">
            Row {{ seat.row }}, Seat {{ seat.seatNumber }} · {{ currency(seat.price) }}
          </li>
        </ul>
        <button class="button secondary" :disabled="busy" @click="removeHold">
          Release all seats</button
        ><RouterLink class="button" to="/checkout">Continue to checkout →</RouterLink></template
      >
      <div v-else>
        <p>No seats are currently held. <RouterLink to="/">Browse events</RouterLink></p>
        <RouterLink
          v-if="expiredEventId && expiredPerformanceId"
          class="button"
          :to="`/event/${expiredEventId}/performance/${expiredPerformanceId}/seating`"
          >Choose seats again</RouterLink
        >
      </div>
    </div>
    <aside class="card">
      <h2>Order summary</h2>
      <p>Total is provided by the API after checkout.</p>
    </aside>
  </section>
  <section v-else-if="route.path === '/checkout'" class="split">
    <form class="card stack" @submit.prevent="checkout">
      <h2>Card payment</h2>
      <p>The theatre's mock payment accepts card number 4545 4545 4545 4545.</p>
      <label class="field"
        >Card number<input
          v-model="cardNumber"
          autocomplete="cc-number"
          inputmode="numeric"
          maxlength="23"
          required
          placeholder="4545 4545 4545 4545"
          @input="cardNumber = cardNumber.replace(/[^0-9 ]/g, '').slice(0, 23)" /></label
      ><label class="field"
        >Promo code (optional)<input v-model="promoCode" autocomplete="off" /></label
      ><button class="button" :disabled="busy || !hold">
        {{ busy ? 'Processing…' : 'Pay securely' }}</button
      ><RouterLink to="/cart">Edit cart</RouterLink>
    </form>
    <aside class="card">
      <h2>Order summary</h2>
      <p v-if="hold">{{ hold.seats.length }} seat(s) · performance {{ hold.performanceId }}</p>
      <div v-else>
        <p>Your seat hold is no longer available.</p>
        <RouterLink
          v-if="expiredEventId && expiredPerformanceId"
          :to="`/event/${expiredEventId}/performance/${expiredPerformanceId}/seating`"
          >Choose seats again</RouterLink
        ><RouterLink v-else to="/cart">Return to cart</RouterLink>
      </div>
    </aside>
  </section>
  <section v-else-if="route.path.includes('/confirmation/') && order" class="card stack">
    <p class="notice success">Your order was completed.</p>
    <h2>Order #{{ order.id }}</h2>
    <p>Status: {{ order.status }}</p>
    <p>Total: {{ currency(order.totalAmount) }} CAD</p>
    <p>{{ date(order.dateTime) }}</p>
    <p v-if="order.paymentReference">Payment reference: {{ order.paymentReference }}</p>
    <h3>Order items</h3>
    <ul>
      <li v-for="item in order.items" :key="item.performanceSeatId">
        Performance seat record #{{ item.performanceSeatId }} · {{ currency(item.priceAtPurchase) }}
      </li>
    </ul>
    <RouterLink class="button" to="/">Back to events →</RouterLink
    ><RouterLink to="/account/tickets">My orders</RouterLink>
  </section>
  <section v-else-if="isAccount" class="stack">
    <div class="card stack">
      <h2>{{ user?.firstName }} {{ user?.lastName }}</h2>
      <p>{{ user?.email }}</p>
      <p>Role: {{ user?.role }}</p>
      <nav class="row">
        <RouterLink to="/account/tickets">My orders</RouterLink
        ><RouterLink to="/account/payments">Payment history</RouterLink>
      </nav>
      <button class="button secondary" @click="joinEmailList">Join email list</button
      ><button class="button secondary" @click="leaveEmailList">Leave email list</button>
      <form v-if="route.path === '/account'" class="stack" @submit.prevent="savePreferences">
        <label class="field">Preferences JSON<textarea v-model="preferences" /></label
        ><button class="button" :disabled="busy">Save preferences</button>
      </form>
    </div>
    <div v-if="route.path.endsWith('/tickets') || route.path.endsWith('/payments')" class="card">
      <h2>Orders</h2>
      <p v-if="!orders.length">No orders yet. <RouterLink to="/">Browse events</RouterLink></p>
      <ul>
        <li v-for="item in orders" :key="item.id">
          <RouterLink :to="`/checkout/confirmation/${item.id}`">Order #{{ item.id }}</RouterLink> ·
          {{ item.status }} · {{ currency(item.totalAmount) }}
        </li>
      </ul>
    </div>
  </section>
  <section v-else-if="route.path === '/review'" class="split">
    <form class="card stack" @submit.prevent="submitReview">
      <h2>Write a venue review</h2>
      <label class="field"
        >Venue ID<input v-model="reviewForm.venueId" type="number" min="1" required /></label
      ><label class="field">Title<input v-model="reviewForm.title" required /></label
      ><label class="field">Review<textarea v-model="reviewForm.body" required /></label
      ><label class="field"
        >Rating<select v-model="reviewForm.rating">
          <option v-for="n in [1, 2, 3, 4, 5]" :key="n" :value="n">{{ n }}</option>
        </select></label
      ><button class="button" :disabled="busy">Submit review</button>
    </form>
    <div class="stack">
      <article v-for="review in reviews" :key="review.id" class="card">
        <h2>{{ review.title }}</h2>
        <p>{{ review.body }}</p>
        <p>{{ review.rating }} / 5 · Venue {{ review.venueId }}</p>
      </article>
    </div>
  </section>
  <form v-else-if="route.path === '/login'" class="card stack form-card" @submit.prevent="login">
    <label class="field"
      >Email<input v-model="loginForm.email" type="email" autocomplete="email" required /></label
    ><label class="field"
      >Password<input
        v-model="loginForm.password"
        type="password"
        autocomplete="current-password"
        required /></label
    ><button class="button" :disabled="busy">Sign in</button
    ><RouterLink to="/register">Create an account</RouterLink
    ><RouterLink to="/password-reset">Forgot password?</RouterLink>
  </form>
  <form
    v-else-if="route.path === '/register'"
    class="card stack form-card"
    @submit.prevent="register"
  >
    <label class="field"
      >First name<input
        v-model="registerForm.firstName"
        autocomplete="given-name"
        required /></label
    ><label class="field"
      >Last name<input v-model="registerForm.lastName" autocomplete="family-name" required /></label
    ><label class="field"
      >Email<input v-model="registerForm.email" type="email" autocomplete="email" required /></label
    ><label class="field"
      >Phone<input v-model="registerForm.phone" type="tel" autocomplete="tel" required /></label
    ><label class="field"
      >Password<input
        v-model="registerForm.password"
        type="password"
        autocomplete="new-password"
        required /></label
    ><button class="button" :disabled="busy">Create account</button
    ><RouterLink to="/login">Back to sign in</RouterLink>
  </form>
  <section v-else-if="route.path === '/password-reset'" class="card stack form-card">
    <form class="stack" @submit.prevent="requestReset">
      <h2>Request reset instructions</h2>
      <label class="field">Email<input v-model="resetForm.email" type="email" required /></label
      ><button class="button">Send instructions</button>
    </form>
    <form class="stack" @submit.prevent="confirmReset">
      <h2>Set a new password</h2>
      <label class="field">Email<input v-model="resetForm.email" type="email" required /></label
      ><label class="field">Reset token<input v-model="resetForm.token" required /></label
      ><label class="field"
        >New password<input v-model="resetForm.newPassword" type="password" required /></label
      ><button class="button">Update password</button>
    </form>
  </section>
  <section v-else-if="route.path === '/403' || route.path === '/error'" class="card">
    <p>{{ error || 'This page is not available.' }}</p>
    <button v-if="route.path === '/error'" class="button secondary" @click="load">Retry</button
    ><RouterLink class="button" to="/">Go to events</RouterLink>
  </section>
  <section v-else class="card">
    <p>{{ error || 'This page is not available.' }}</p>
    <RouterLink class="button" to="/">Go to events</RouterLink>
  </section>
</template>
