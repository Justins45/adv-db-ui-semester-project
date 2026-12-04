# Theatre ticketing web apps

The patron site runs from `frontend/` and the staff site runs from `admin/`. Both use Vue 3, TypeScript, Vue Router file-based routing, Pinia, Axios, and Bun. Shared request/auth code and sizing/theme tokens live in `shared/`; dev tooling is declared at the repository root.

```sh
bun install
bun run --filter frontend dev    # http://localhost:5173
bun run --filter admin dev       # http://localhost:5174
bun run --filter frontend build
bun run --filter admin build
```

Shared sizing and patron semantic tokens are in `shared/src/shared.css`; the neutral admin palette is isolated in `shared/src/admin-theme.css`. The shared Axios setup and Pinia auth store are in `shared/src/api.ts` and `shared/src/auth.ts`.

Set `VITE_API_BASE_URL` in either app to override the default `http://localhost:5045/api` (the API's `http` launch profile). The API permits `http://localhost:5173` and `http://localhost:5174`. If you launch the API with its `https` profile, use `https://localhost:7218/api` instead. The current API returns a bearer token in the login response rather than setting a cookie, so each app has a separate session. No API security behavior is replaced by the client route guards.

## Routes

- Patron routes: `/`, `/event/:eventId`, `/event/:eventId/performance/:performanceId/seating`, `/cart`, `/checkout`, `/checkout/confirmation/:orderId`, `/account`, `/account/tickets`, `/account/payments`, `/review`, `/login`, `/register`, `/password-reset`, `/403`, `/error`, and a catch-all not-found route.
- Admin routes: `/`, `/login`, `/event`, `/event/create`, `/event/:eventId/edit`, `/event/:eventId/performance`, `/event/:eventId/performance/create`, `/promotion`, `/promotion/create`, `/promotion/:id/edit`, `/genre`, `/genre/create`, `/genre/:id/edit`, `/patron`, `/review`, `/setup`, and `/403`.

Admin URLs have no `/admin` prefix in the admin app. Unsupported API-dependent flows are tracked in [`docs/un-completed.md`](docs/un-completed.md).

## Payment states

- Success: `4545 4545 4545 4545`.
- Decline: any other 15 or 16 digit card number; the API returns 402.
- Empty/invalid: submit with the required card field empty or enter a number with the wrong digit count.
- Seat conflict: another user must take a seat before hold creation/checkout; the API returns 409.
- Expired hold: let the API-provided `heldUntil` time elapse.

No Luhn check runs. Card numbers are sent only in the checkout request and are not saved in Pinia, browser storage, or logs.
