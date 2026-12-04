<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import { RouterLink, useRoute, useRouter } from 'vue-router'
import { api, problemMessage } from '@theatre/shared/api'
import { useAuthStore } from '@theatre/shared/auth'
import { EventStatuses, PerformanceStatuses, Roles } from '@theatre/shared/types'
import type {
  EventSummary,
  EventDetail,
  Genre,
  PromoCode,
  Patron,
  Review,
} from '@theatre/shared/types'

const route = useRoute()
const router = useRouter()
const auth = useAuthStore()
const busy = ref(false)
const error = ref('')
const notice = ref('')
const events = ref<EventSummary[]>([])
const genres = ref<Genre[]>([])
const promos = ref<PromoCode[]>([])
const patrons = ref<Patron[]>([])
const reviews = ref<Review[]>([])
const currentEvent = ref<EventDetail | null>(null)
const wheelchairOnly = ref(false)
const page = computed(() => route.path.split('/').filter(Boolean))
const title = computed(() =>
  page.value[0] === 'login'
    ? 'Staff sign in'
    : page.value[0] === 'event'
      ? page.value.includes('create')
        ? 'Create event'
        : page.value.includes('edit')
          ? 'Edit event'
          : page.value.includes('performance')
            ? 'Performances'
            : 'Events'
      : page.value[0] === 'promotion'
        ? page.value.includes('create')
          ? 'Create promotion code'
          : page.value.includes('edit')
            ? 'Edit promotion code'
            : 'Promotion codes'
        : page.value[0] === 'genre'
          ? page.value.includes('create')
            ? 'Create genre'
            : page.value.includes('edit')
              ? 'Edit genre'
              : 'Genres'
          : page.value[0] === 'patron'
            ? 'Patron support'
            : page.value[0] === 'review'
              ? 'Reviews'
              : page.value[0] === 'setup'
                ? 'Venue and seat setup'
                : 'Administration',
)
const isAdmin = computed(() => auth.user?.role === Roles.ADMIN)

async function load() {
  busy.value = true
  error.value = ''
  notice.value = ''
  try {
    const requiresAdmin =
      page.value[0] === 'setup' ||
      page.value[0] === 'patron' ||
      page.value[0] === 'promotion' ||
      (page.value[0] === 'event' && page.value.length > 1)
    if (requiresAdmin && !isAdmin.value) {
      error.value = 'The API requires the ADMIN role for this endpoint.'
      return
    }
    if (page.value[0] === 'event' && page.value.length === 1)
      events.value = (await api.get<EventSummary[]>('/events')).data
    if (
      page.value[0] === 'event' &&
      page.value[1] &&
      page.value[1] !== 'create' &&
      page.value[2] === 'edit'
    ) {
      const [detail, availableGenres] = await Promise.all([
        api.get<EventDetail>(`/events/${page.value[1]}`),
        api.get<Genre[]>('/genres'),
      ])
      currentEvent.value = detail.data
      genres.value = availableGenres.data
      try {
        const response = await api.get<Blob>(`/events/${page.value[1]}/image`, {
          responseType: 'blob',
        })
        eventForm.value.image = await blobToBase64(response.data)
      } catch {
        eventForm.value.image = null
      }
    }
    if (page.value[0] === 'promotion' && page.value.length === 1)
      promos.value = (await api.get<PromoCode[]>('/admin/promo-codes')).data
    if (
      page.value[0] === 'genre' &&
      (page.value[1] === 'create' || page.value[2] === 'edit' || page.value.length === 1)
    )
      genres.value = (await api.get<Genre[]>('/genres')).data
    if (page.value[0] === 'promotion' && page.value[2] === 'edit') {
      promos.value = (await api.get<PromoCode[]>('/admin/promo-codes')).data
      const item = promos.value.find((promo) => promo.id === Number(page.value[1]))
      if (item)
        promoForm.value = {
          code: item.code,
          dOff: item.dOff ?? '',
          pOff: item.pOff ?? '',
          active: item.active,
          expiryDate: item.expiryDate.slice(0, 16),
        }
    }
    if (page.value[0] === 'patron')
      patrons.value = (
        await api.get<Patron[]>('/admin/patrons', {
          params: wheelchairOnly.value ? { wheelchair: true } : {},
        })
      ).data
    if (page.value[0] === 'review') reviews.value = (await api.get<Review[]>('/reviews')).data
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
watch(() => route.fullPath, load)
onMounted(load)
watch(wheelchairOnly, () => {
  if (page.value[0] === 'patron') void load()
})

const loginForm = ref({ email: '', password: '' })
async function login() {
  busy.value = true
  error.value = ''
  try {
    await auth.login(loginForm.value.email, loginForm.value.password)
    if (
      ![Roles.STAFF, Roles.ADMIN].includes(
        auth.user?.role as typeof Roles.STAFF | typeof Roles.ADMIN,
      )
    ) {
      await auth.logout()
      throw new Error('This account does not have staff access.')
    }
    await router.replace(String(route.query.redirect || '/'))
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}

const eventForm = ref<{
  title: string
  description: string
  status: string
  liveDate: string
  genreIds: number[]
  image: string | null
}>({
  title: '',
  description: '',
  status: EventStatuses.ACTIVE,
  liveDate: '',
  genreIds: [],
  image: null,
})
watch(
  [currentEvent, genres],
  ([value, availableGenres]) => {
    if (value)
      eventForm.value = {
        ...eventForm.value,
        title: value.title,
        description: value.description || '',
        status: value.status,
        liveDate: value.liveDate?.slice(0, 16) || '',
        genreIds: availableGenres
          .filter((genre) => value.genres.includes(genre.name))
          .map((genre) => genre.id),
      }
  },
  { immediate: true },
)
function blobToBase64(blob: Blob) {
  return blob.arrayBuffer().then((buffer) => {
    const bytes = new Uint8Array(buffer)
    let binary = ''
    for (let start = 0; start < bytes.length; start += 0x8000)
      binary += String.fromCharCode(...bytes.subarray(start, start + 0x8000))
    return btoa(binary)
  })
}
async function chooseEventImage(event: Event) {
  const file = (event.target as HTMLInputElement).files?.[0]
  if (file) eventForm.value.image = await blobToBase64(file)
}
async function saveEvent() {
  busy.value = true
  try {
    const body = {
      ...eventForm.value,
      liveDate: new Date(eventForm.value.liveDate).toISOString(),
      genreIds: eventForm.value.genreIds,
    }
    if (page.value.includes('edit')) await api.put(`/admin/events/${page.value[1]}`, body)
    else await api.post('/admin/events', body)
    notice.value = 'Event saved.'
    await router.push('/event')
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
async function deleteEvent(id: number) {
  if (!confirm(`Delete event ${id}?`)) return
  try {
    await api.delete(`/admin/events/${id}`)
    await load()
  } catch (e) {
    error.value = problemMessage(e)
  }
}

const promoForm = ref({
  code: '',
  dOff: '' as string | number,
  pOff: '' as string | number,
  active: true,
  expiryDate: '',
})
async function savePromo() {
  busy.value = true
  try {
    const body = {
      code: promoForm.value.code,
      dOff: promoForm.value.dOff === '' ? null : Number(promoForm.value.dOff),
      pOff: promoForm.value.pOff === '' ? null : Number(promoForm.value.pOff),
      active: promoForm.value.active,
      expiryDate: new Date(promoForm.value.expiryDate).toISOString(),
    }
    const id = route.params.id
    if (id) await api.put(`/admin/promo-codes/${id}`, body)
    else await api.post('/admin/promo-codes', body)
    notice.value = 'Promotion code saved.'
    await router.push('/promotion')
  } catch (e) {
    error.value = problemMessage(e)
  } finally {
    busy.value = false
  }
}
async function deletePromo(id: number) {
  try {
    await api.delete(`/admin/promo-codes/${id}`)
    await load()
  } catch (e) {
    error.value = problemMessage(e)
  }
}
const genreForm = ref({ name: '', active: true })
async function saveGenre() {
  try {
    if (route.params.id) await api.put(`/admin/genres/${route.params.id}`, genreForm.value)
    else await api.post('/admin/genres', genreForm.value)
    await router.push('/genre')
  } catch (e) {
    error.value = problemMessage(e)
  }
}
watch(
  genres,
  (items) => {
    if (page.value[0] === 'genre' && page.value[2] === 'edit') {
      const item = items.find((genre) => genre.id === Number(page.value[1]))
      if (item) genreForm.value = { name: item.name, active: item.active }
    }
  },
  { immediate: true },
)
async function deleteGenre(id: number) {
  try {
    await api.delete(`/admin/genres/${id}`)
    await load()
  } catch (e) {
    error.value = problemMessage(e)
  }
}
const points = ref<Record<number, number>>({})
async function changePoints(id: number) {
  try {
    await api.post(`/admin/patrons/${id}/points`, { amount: Number(points.value[id]) })
    notice.value = 'Points updated.'
    await load()
  } catch (e) {
    error.value = problemMessage(e)
  }
}
async function removeReview(id: number) {
  try {
    await api.delete(`/reviews/${id}`)
    await load()
  } catch (e) {
    error.value = problemMessage(e)
  }
}

const performanceForm = ref({
  eventId: Number(route.params.eventId) || 0,
  stageId: 0,
  dateTime: '',
  status: PerformanceStatuses.SCHEDULED,
  pricesBySection: '{}',
  performerIds: '[]',
})
async function createPerformance() {
  try {
    await api.post('/admin/performances', {
      ...performanceForm.value,
      dateTime: new Date(performanceForm.value.dateTime).toISOString(),
      pricesBySection: JSON.parse(performanceForm.value.pricesBySection),
      performerIds: JSON.parse(performanceForm.value.performerIds),
    })
    notice.value = 'Performance created.'
    await router.push(`/event/${performanceForm.value.eventId}/performance`)
  } catch (e) {
    error.value = problemMessage(e)
  }
}
const venueForm = ref({ name: '', address: '', city: '', province: '', postalCode: '' })
const stageForm = ref({ venueId: 0, name: '' })
const sectionForm = ref({ stageId: 0, name: '' })
const seatForm = ref({ sectionId: 0, rows: '' })
const performerForm = ref({ firstName: '', lastName: '', email: '', phone: '', performerRole: '' })
const roleForm = ref<{ personId: number; role: string; assignedVenue: number }>({
  personId: 0,
  role: Roles.STAFF,
  assignedVenue: 0,
})
const performerDeleteId = ref(0)
async function createVenue() {
  try {
    const { data } = await api.post<{ id: number }>('/admin/venues', venueForm.value)
    notice.value = `Venue created with ID ${data.id}.`
  } catch (e) {
    error.value = problemMessage(e)
  }
}
async function createStage() {
  try {
    const { data } = await api.post<{ id: number }>('/admin/stages', stageForm.value)
    notice.value = `Stage created with ID ${data.id}.`
  } catch (e) {
    error.value = problemMessage(e)
  }
}
async function createSection() {
  try {
    const { data } = await api.post<{ id: number }>('/admin/sections', sectionForm.value)
    notice.value = `Section created with ID ${data.id}.`
  } catch (e) {
    error.value = problemMessage(e)
  }
}
async function createSeats() {
  try {
    const seats = seatForm.value.rows
      .split('\n')
      .map((row) => row.trim())
      .filter(Boolean)
      .map((value) => {
        const [row, seatNumber] = value.split(',').map((part) => part.trim())
        return { row, seatNumber: Number(seatNumber) }
      })
    const { data } = await api.post(`/admin/sections/${seatForm.value.sectionId}/seats`, { seats })
    notice.value = `${data.length} seat(s) created.`
  } catch (e) {
    error.value = problemMessage(e)
  }
}
async function createPerformer() {
  try {
    const { data } = await api.post<{ id: number }>('/admin/performers', performerForm.value)
    notice.value = `Performer created with ID ${data.id}.`
  } catch (e) {
    error.value = problemMessage(e)
  }
}
async function deletePerformer() {
  try {
    await api.delete(`/admin/performers/${performerDeleteId.value}`)
    notice.value = 'Performer deleted.'
  } catch (e) {
    error.value = problemMessage(e)
  }
}
async function setRole() {
  try {
    await api.put(`/admin/people/${roleForm.value.personId}/role`, {
      role: roleForm.value.role,
      ...(roleForm.value.role === Roles.PATRON
        ? {}
        : { assignedVenue: roleForm.value.assignedVenue }),
    })
    notice.value = 'Role updated.'
  } catch (e) {
    error.value = problemMessage(e)
  }
}
</script>

<template>
  <header class="page-head">
    <h1>{{ title }}</h1>
    <RouterLink
      v-if="page[0] === 'event' && page.length === 1 && isAdmin"
      class="button"
      to="/event/create"
      >Create event</RouterLink
    ><RouterLink
      v-if="page[0] === 'promotion' && page.length === 1 && isAdmin"
      class="button"
      to="/promotion/create"
      >Create promotion</RouterLink
    ><RouterLink
      v-if="page[0] === 'genre' && page.length === 1 && isAdmin"
      class="button"
      to="/genre/create"
      >Create genre</RouterLink
    >
  </header>
  <div v-if="error" class="notice error" role="alert">
    {{ error }} <button @click="load">Retry</button>
  </div>
  <p v-if="notice" class="notice" role="status">{{ notice }}</p>
  <p v-if="busy" class="muted">Loading…</p>
  <form v-if="page[0] === 'login'" class="card stack narrow" @submit.prevent="login">
    <label class="field"
      >Email<input v-model="loginForm.email" type="email" autocomplete="username" required /></label
    ><label class="field"
      >Password<input
        v-model="loginForm.password"
        type="password"
        autocomplete="current-password"
        required /></label
    ><button class="button" :disabled="busy">Sign in</button>
  </form>
  <section v-else-if="page.length === 0" class="grid">
    <RouterLink class="card stack" to="/event"
      ><h2>Events</h2>
      <p>Browse currently active events.</p></RouterLink
    ><RouterLink class="card stack" to="/promotion"
      ><h2>Promotion codes</h2>
      <p>Manage the promo codes exposed by the API.</p></RouterLink
    ><RouterLink class="card stack" to="/genre"
      ><h2>Genres</h2>
      <p>View active genres and manage known IDs.</p></RouterLink
    ><RouterLink class="card stack" to="/patron"
      ><h2>Patrons</h2>
      <p>View patron summaries and adjust points.</p></RouterLink
    ><RouterLink class="card stack" to="/setup"
      ><h2>Venue setup</h2>
      <p>Create venues, stages, sections, seats, performers, and assign roles.</p></RouterLink
    >
  </section>
  <section v-else-if="page[0] === 'event' && page.length === 1" class="card">
    <p v-if="!events.length">No active events are available through the catalogue endpoint.</p>
    <table v-else>
      <thead>
        <tr>
          <th>Event</th>
          <th>Status</th>
          <th>Live date</th>
          <th>Actions</th>
        </tr>
      </thead>
      <tbody>
        <tr v-for="event in events" :key="event.id">
          <td>{{ event.title }}</td>
          <td>{{ event.status }}</td>
          <td>{{ event.liveDate }}</td>
          <td class="row">
            <RouterLink :to="`/event/${event.id}/edit`">Edit</RouterLink
            ><RouterLink :to="`/event/${event.id}/performance`">Performances</RouterLink
            ><button v-if="isAdmin" @click="deleteEvent(event.id)">Delete</button>
          </td>
        </tr>
      </tbody>
    </table>
    <p class="muted">The API's event list returns active public events only.</p>
  </section>
  <form
    v-else-if="page[0] === 'event' && (page[1] === 'create' || page[2] === 'edit')"
    class="card stack narrow"
    @submit.prevent="saveEvent"
  >
    <label class="field">Title<input v-model="eventForm.title" required /></label
    ><label class="field">Description<textarea v-model="eventForm.description" required /></label
    ><label class="field"
      >Status<select v-model="eventForm.status">
        <option :value="EventStatuses.ACTIVE">ACTIVE</option>
      </select></label
    ><label class="field"
      >Live date<input v-model="eventForm.liveDate" type="datetime-local" required /></label
    ><label class="field"
      >Genre IDs (comma separated)<input
        :value="eventForm.genreIds.join(',')"
        @input="
          eventForm.genreIds = ($event.target as HTMLInputElement).value
            .split(',')
            .map(Number)
            .filter(Boolean)
        " /></label
    ><label class="field"
      >Event image<input type="file" accept="image/*" @change="chooseEventImage" /></label
    ><button class="button" :disabled="busy || !isAdmin">Save event</button>
    <p v-if="!isAdmin" class="muted">ADMIN role is required for changes.</p>
  </form>
  <section
    v-else-if="page[0] === 'event' && page.includes('performance') && page.length <= 3"
    class="card stack"
  >
    <p>
      The API has no performance-list endpoint. Create a performance with the form below where
      supported.
    </p>
    <RouterLink class="button" :to="`/event/${page[1]}/performance/create`"
      >Create performance</RouterLink
    >
  </section>
  <form
    v-else-if="page[0] === 'event' && page.includes('performance') && page.includes('create')"
    class="card stack narrow"
    @submit.prevent="createPerformance"
  >
    <label class="field"
      >Event ID<input v-model.number="performanceForm.eventId" type="number" required /></label
    ><label class="field"
      >Stage ID<input v-model.number="performanceForm.stageId" type="number" required /></label
    ><label class="field"
      >Date and time<input
        v-model="performanceForm.dateTime"
        type="datetime-local"
        required /></label
    ><label class="field"
      >Status<select v-model="performanceForm.status">
        <option :value="PerformanceStatuses.SCHEDULED">SCHEDULED</option>
      </select></label
    ><label class="field"
      >Prices by section (JSON)<textarea v-model="performanceForm.pricesBySection" /></label
    ><label class="field"
      >Performer IDs (JSON)<textarea v-model="performanceForm.performerIds" /></label
    ><button class="button" :disabled="!isAdmin">Create performance</button>
  </form>
  <section v-else-if="page[0] === 'promotion' && page.length === 1" class="card">
    <p v-if="!promos.length">No promotion codes.</p>
    <table v-else>
      <thead>
        <tr>
          <th>Code</th>
          <th>Fixed discount</th>
          <th>Discount fraction</th>
          <th>Active</th>
          <th>Expires</th>
          <th>Actions</th>
        </tr>
      </thead>
      <tbody>
        <tr v-for="promo in promos" :key="promo.id">
          <td>{{ promo.code }}</td>
          <td>{{ promo.dOff ?? '—' }}</td>
          <td>{{ promo.pOff ?? '—' }}</td>
          <td>{{ promo.active }}</td>
          <td>{{ promo.expiryDate }}</td>
          <td>
            <RouterLink :to="`/promotion/${promo.id}/edit`">Edit</RouterLink>
            <button :disabled="!isAdmin" @click="deletePromo(promo.id)">Delete</button>
          </td>
        </tr>
      </tbody>
    </table>
  </section>
  <form
    v-else-if="page[0] === 'promotion' && (page.includes('create') || page.includes('edit'))"
    class="card stack narrow"
    @submit.prevent="savePromo"
  >
    <label class="field">Code<input v-model="promoForm.code" required /></label
    ><label class="field"
      >Fixed discount (CAD)<input
        v-model="promoForm.dOff"
        type="number"
        min="0"
        step=".01" /></label
    ><label class="field"
      >Percent discount fraction (0–1)<input
        v-model="promoForm.pOff"
        type="number"
        min="0"
        max="1"
        step=".01" /></label
    ><label class="field"
      >Expiry<input v-model="promoForm.expiryDate" type="datetime-local" required /></label
    ><label><input v-model="promoForm.active" type="checkbox" /> Active</label
    ><button class="button" :disabled="!isAdmin">Save promotion code</button>
  </form>
  <section v-else-if="page[0] === 'genre' && page.length === 1" class="card">
    <p>The API only lists active genres.</p>
    <p v-for="item in genres" :key="item.id" class="row">
      {{ item.name }} · ID {{ item.id }} <RouterLink :to="`/genre/${item.id}/edit`">Edit</RouterLink
      ><button :disabled="!isAdmin" @click="deleteGenre(item.id)">Delete</button>
    </p>
  </section>
  <form
    v-else-if="page[0] === 'genre' && (page.includes('create') || page.includes('edit'))"
    class="card stack narrow"
    @submit.prevent="saveGenre"
  >
    <label class="field">Name<input v-model="genreForm.name" required /></label
    ><label><input v-model="genreForm.active" type="checkbox" /> Active</label
    ><button class="button" :disabled="!isAdmin">Save genre</button>
  </form>
  <section v-else-if="page[0] === 'patron'" class="card">
    <p>
      The API supports listing patrons and changing points. It does not provide patron detail,
      account edits, email-subscription listings, or staff ticket assignment.
    </p>
    <label
      ><input v-model="wheelchairOnly" type="checkbox" /> Wheelchair accessible preference</label
    >
    <table>
      <thead>
        <tr>
          <th>Patron</th>
          <th>Email</th>
          <th>Points</th>
          <th>Preferences</th>
          <th>Adjust points</th>
        </tr>
      </thead>
      <tbody>
        <tr v-for="patron in patrons" :key="patron.id">
          <td>{{ patron.firstName }} {{ patron.lastName }}</td>
          <td>{{ patron.email }}</td>
          <td>{{ patron.pointsBalance }}</td>
          <td>{{ patron.preferences }}</td>
          <td class="row">
            <input
              v-model.number="points[patron.id]"
              type="number"
              aria-label="Points adjustment"
            /><button :disabled="!isAdmin" @click="changePoints(patron.id)">Apply</button>
          </td>
        </tr>
      </tbody>
    </table>
  </section>
  <section v-else-if="page[0] === 'review'" class="grid">
    <article v-for="review in reviews" :key="review.id" class="card stack">
      <h2>{{ review.title }} · {{ review.rating }}/5</h2>
      <p>{{ review.body }}</p>
      <p class="muted">Venue {{ review.venueId }} · Person {{ review.personId }}</p>
      <button v-if="review.personId === auth.user?.id" @click="removeReview(review.id)">
        Delete own review
      </button>
    </article>
  </section>
  <section v-else-if="page[0] === 'setup'" class="grid">
    <form class="card stack" @submit.prevent="createVenue">
      <h2>Create venue</h2>
      <label
        v-for="field in ['name', 'address', 'city', 'province', 'postalCode'] as const"
        :key="field"
        class="field"
        >{{ field }}<input v-model="venueForm[field]" required /></label
      ><button class="button" :disabled="!isAdmin">Create venue</button>
    </form>
    <form class="card stack" @submit.prevent="createStage">
      <h2>Create stage</h2>
      <label class="field"
        >Venue ID<input v-model.number="stageForm.venueId" type="number" required /></label
      ><label class="field">Name<input v-model="stageForm.name" required /></label
      ><button class="button" :disabled="!isAdmin">Create stage</button>
    </form>
    <form class="card stack" @submit.prevent="createSection">
      <h2>Create section</h2>
      <label class="field"
        >Stage ID<input v-model.number="sectionForm.stageId" type="number" required /></label
      ><label class="field">Name<input v-model="sectionForm.name" required /></label
      ><button class="button" :disabled="!isAdmin">Create section</button>
    </form>
    <form class="card stack" @submit.prevent="createSeats">
      <h2>Add seats</h2>
      <label class="field"
        >Section ID<input v-model.number="seatForm.sectionId" type="number" required /></label
      ><label class="field"
        >One row,seatNumber per line<textarea
          v-model="seatForm.rows"
          placeholder="A,1&#10;A,2"
          required
        /></label
      ><button class="button" :disabled="!isAdmin">Add seats</button>
    </form>
    <form class="card stack" @submit.prevent="createPerformer">
      <h2>Create performer</h2>
      <label
        v-for="field in ['firstName', 'lastName', 'email', 'phone', 'performerRole'] as const"
        :key="field"
        class="field"
        >{{ field }}<input v-model="performerForm[field]" required /></label
      ><button class="button" :disabled="!isAdmin">Create performer</button>
    </form>
    <form class="card stack" @submit.prevent="deletePerformer">
      <h2>Delete performer</h2>
      <label class="field"
        >Performer ID<input v-model.number="performerDeleteId" type="number" required /></label
      ><button class="button secondary" :disabled="!isAdmin">Delete performer</button>
    </form>
    <form class="card stack" @submit.prevent="setRole">
      <h2>Change person role</h2>
      <label class="field"
        >Person ID<input v-model.number="roleForm.personId" type="number" required /></label
      ><label class="field"
        >Role<select v-model="roleForm.role">
          <option :value="Roles.PATRON">PATRON</option>
          <option :value="Roles.STAFF">STAFF</option>
          <option :value="Roles.ADMIN">ADMIN</option>
        </select></label
      ><label v-if="roleForm.role !== Roles.PATRON" class="field"
        >Assigned venue ID<input
          v-model.number="roleForm.assignedVenue"
          type="number"
          required /></label
      ><button class="button" :disabled="!isAdmin">Update role</button>
    </form>
  </section>
  <section v-else-if="page[0] === '403'" class="card">
    <h2>Access denied</h2>
    <p>Your account does not have access to this app.</p>
  </section>
  <section v-else class="card stack">
    <p>This management screen requires an endpoint or lookup the current API does not expose.</p>
    <RouterLink to="/event">Back to events</RouterLink>
  </section>
</template>

<style scoped>
.narrow {
  max-width: 42rem;
}
</style>
