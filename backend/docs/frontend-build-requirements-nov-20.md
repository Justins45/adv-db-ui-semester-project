# Frontend Build Requirements (Nov 20)

Supersedes the earlier build doc. Combines the stack/page plan with the Figma-based `PATRON_PAGES_PROMPT.md`.

## 0. Source-of-truth rules

1. **The API is the source of truth.** Where the Figma frames or the old patron prompt disagree with the API, follow the API (see section 6).
2. **Render only what the API returns.** If a design element has no API field behind it, drop the element. Do not invent data or hardcode it. The Figma content ("The Midnight Garden", Toronto, Lantern Playhouse) is placeholder.
3. **Never compute pricing, fees, tax, discounts or availability in the frontend.** Display what the API returns.
4. Design images are in `design-reference/` (desktop 1440 plus one mobile seat-map frame). They do not show every error state; section 7 has the exact copy for those.
5. Build order: tokens, base components, pages in flow order, error/recovery states, responsive pass, accessibility pass.

## 1. Stack

- Vue 3 (Composition API, `<script setup>`), Vue Router (built-in file-based routing), Pinia, Axios. One app serves patron and admin.
- **Routing:** `VueRouter()` from `vue-router/vite`, placed before `Vue()` in `vite.config`. Pages live in `src/pages`. Routes come from `vue-router/auto-routes`. URL = file path; dynamic params use `[param]`. Per-page meta uses `definePage()`.
  - A page that owns a URL with children is `index.vue` inside its folder. Never put `[param].vue` beside a `[param]/` folder.
  - `src/pages/[...path].vue` is the 404 catch-all.
  - Resource folders are singular: `event/5/performance/3/seating`.
- **Auth:** JWT in an httpOnly cookie. JS cannot read it.
  - Role claim values are upper-case: `PATRON | STAFF | ADMIN`.
  - Pinia `auth` store holds `user` and `role`. On app load call `GET /me` once. A 401 from `/me` means logged out and is not an error.
  - `router.beforeEach` checks `meta.requiresAuth` and `meta.roles`. Guards are UX only; the API enforces roles.
  - Patron-owned pages (account, tickets, payments, cart) use endpoints that identify the patron from the cookie. Never send a patron ID from the frontend for these.
- **Axios:** one instance in `src/api/`, base URL from env, `withCredentials: true`. Interceptor:
  - 401 (except `/me`): clear auth, go to login with `?redirect=<current path>`
  - 403: `/403`
  - 404 on a page load: not-found page
  - 409 on add-to-cart or checkout: "Those seats were just taken" state (status code is an assumption; confirm in the API contract)
  - 400/422: inline field errors
  - 5xx / network: `/error` page or toast

## 2. Structure

- `pages/` is patron, `pages/admin/` is admin; admin sub-routes are folders.
- Patron layout (header, footer) is the default in `App.vue`. `pages/admin.vue` is the admin layout (parent route with `<RouterView/>`) and hides its nav on `/admin/login`.
- Components use semantic tokens only, never primitives or raw hex.

## 3. Styling

- `shared.css` (patron and admin): font sizes, spacing, radius, elevation, button sizes (sm/md/lg), form control sizing.
- Colours are CSS variables set by `.theme-patron` / `.theme-admin` on the layout. Admin palette: TBD.
- Font: Inter (self-host or Google Fonts) with a `system-ui` fallback.
- **Only four sizes:** 32 (h1), 24 (h2), 16 (body, labels, links, buttons), 12 (captions, help text). Use rem. Line heights 40 / 32 / 24 / 16. Weights: headings and buttons 600, body 400, nav and labels 500. Ignore the Figma text styles named "Heading 1", "Body default", "label" and "error message" (never used on screens).
- **Spacing:** 8px grid, 4px half step. Tokens 4, 8, 16, 24; control padding 16, field gap 8, section gap 24; larger gaps are multiples of 8.
- **Radius:** 8px controls and cards, 4px seats, 999px pills and tags.
- **Elevation** (always with a 1px `--colour-border-subtle` border): card `0 4px 16px rgba(17,24,39,0.04)`, card hover `0 8px 24px rgba(17,24,39,0.12)`, modal/bottom sheet `0 16px 48px rgba(17,24,39,0.24)`.
- **Icons:** line icons, 16 or 24px, 1.5-2px stroke, `currentColor` (Lucide is fine).
- **Focus:** `:focus-visible`, 2px `--colour-focus-ring` outline with a 2px offset.

### Patron theme (`.theme-patron`)

Primitives:
```
--purple-950:#10002B; --purple-900:#240046; --purple-700:#3C096C; --purple-300:#C9A7EB; --purple-100:#EFE6F7;
--rose-600:#A63446;   --rose-100:#F5E1E5;
--red-600:#DC2626;    --red-200:#FECACA;
--green-700:#15803D;
--amber-700:#B45309;  --amber-100:#FEF3C7;
--gray-900:#111827; --gray-500:#6B7280; --gray-300:#D1D5DB; --gray-200:#E5E7EB; --gray-50:#F9FAFB; --white:#FFFFFF;
```
Semantic (what components use):
```
--colour-action-primary: var(--purple-700);   --colour-action-primary-hover: var(--purple-900);
--colour-text-on-action: var(--white);
--colour-text-primary: var(--gray-900);       --colour-text-muted: var(--gray-500);
--colour-text-success: var(--green-700);
--colour-surface-page: var(--white);          --colour-surface-background: var(--gray-50);
--colour-surface-hover: var(--gray-200);      --colour-surface-selected: var(--purple-100);
--colour-surface-disabled: var(--gray-300);
--colour-surface-inverse: var(--purple-950);  --colour-surface-inverse-hover: var(--purple-900);
--colour-text-on-inverse: var(--white);       --colour-text-on-inverse-active: var(--purple-300);
--colour-accent: var(--rose-600);             --colour-accent-text: var(--rose-600);
--colour-accent-surface: var(--rose-100);
--colour-border-default: var(--gray-500);     --colour-border-subtle: var(--gray-200);
--colour-border-hover: var(--gray-900);
--colour-focus-ring: var(--purple-950);       --colour-focus-ring-inverse: var(--purple-300);
--colour-status-error: var(--red-600);        --colour-bg-error: var(--red-200);
--colour-status-success: var(--green-700);
--colour-status-warning: var(--amber-700);    --colour-bg-warning: var(--amber-100);
--colour-status-info: var(--purple-700);      --colour-bg-info: var(--purple-100);
```
Any blue/teal values in older notes are out of date.

## 4. Components (patron)

| Component | States | Notes |
|---|---|---|
| Button | Primary, Secondary x Default, Hover, Focus, Disabled, Loading | 48px tall, 8px radius. Secondary = white fill, 1px purple border. Loading swaps the label for a spinner, keeps width, sets `aria-busy`. |
| Text field | Default, Hover, Focus, Filled, Disabled, Error | Label above, 48px input, 12px muted help text below. Error keeps the value, red border, icon in field, icon + message below. Use `aria-describedby` and `aria-invalid`. |
| Seat | Available, Hover, Focus, Selected, Unavailable | Available: white, gray-500 border, number. Selected: purple-700 fill, white bold number. Unavailable: gray-300 fill, no number, disabled. |
| Link | Default, Hover, Focus | purple-700, underline on hover. |
| Icon button | Default, Hover, Focus, Disabled | 44x44 target, needs an accessible name. |
| Date chip | Default, Hover, Focus, Selected, Disabled | Selected = purple-100 fill + purple border. |
| Time slot | Default, Hover, Focus, Selected, Sold out | Sold out = strikethrough + red "Sold out". Selected shows a check; show "Few seats left" only if the API says so. |
| Tag | Accent, Category, Error, Success | Pill. Category = rose-100 bg + rose-600 text. Error/Success include an icon. |
| Banner | Error, Seat hold | Error: `--colour-bg-error`, red-600 1px border, icon, title, text, two buttons. Seat hold: `--colour-accent-surface`, clock icon, "Seats held for you / Released when the timer ends", `mm:ss` countdown on the right. |
| Progress step | Complete, Current, Upcoming | Seats > Cart > Checkout > Confirmation. Use `<ol>` and `aria-current="step"`. Mobile: "Step 1 of 4 · Seats" with a 4-segment bar. |
| Line item | Ticket, Charge, Total | Ticket: "Row C, Seat 5" + section in rose-600 12px + price + remove. Total: bold label, 24px amount. |
| Production card | Default, Hover, Focus | Poster, category tag, title (24px), run dates (12px muted), "From $X CAD" + arrow. Whole card is one link; poster has alt text. |
| Dialog | Leave, Processing | Focus trap, Esc closes, restore focus on close, `aria-modal`, labelled by its title. |

Header: logo, nav, "Search productions" field, account icon button. Footer: gray-50 background, logo, tagline, address, link columns, legal row. Both on every patron page. Their content comes from the API or config (see open questions).

## 5. Patron pages

| Page | Route | Access | Notes |
|---|---|---|---|
| Landing / event list | `/` | Public | Heading "Stories worth stepping out for." Featured production panel, then "Upcoming productions" grid (3 columns, 1 on mobile) with count and "All prices in CAD" |
| Event details | `/event/[eventId]/` | Public | Back link "All productions"; genre tag, title, poster, synopsis; sticky booking card (date chips, time slots, selected performance summary, "Select seats →"); performances listed below a divider |
| Seat selection | `/event/[eventId]/performance/[performanceId]/seating` | Public to view; login needed to add to cart | Progress step 1 |
| Cart | `/cart` | Logged in | Progress step 2 |
| Checkout | `/checkout` | Logged in, active non-empty cart | Progress step 3: contact details + card payment on one page |
| Confirmation | `/checkout/confirmation/[orderId]` | Logged in | Progress step 4 |
| Account | `/account` | Logged in | Own account info |
| My tickets | `/account/tickets` | Logged in | |
| Payment history | `/account/payments` | Logged in | |
| Review | `/review` | Logged in | One form; reviews attach to the venue |
| Login / Register | `/login`, `/register` | Logged out | Logout is an action in the account menu |

### Seat selection
- Generate the map from the API's section, seat and performance-seat data. Never hardcode the layout. Real data: 3 sections per stage (Orchestra / Mezzanine / Balcony), rows A-C, seats 1-8.
- One tinted block per section, in API order: first `--colour-surface-selected`, second `--colour-accent-surface`, third `--colour-surface-background`. Each block shows its name and the price per seat from the API. Row letters on both sides; gaps are aisles.
- Seat status (upper-case from the API): `AVAILABLE` shows as Available. `HELD` (by someone else), `SOLD` and `UNAVAILABLE` all show as Unavailable. "Selected" is client state only.
- Selected seats live in Pinia. SVG: one element per seat with `data-seat-id`, one delegated click handler (`closest()`), selection class applied from state.
- Legend: Available / Selected / Unavailable. STAGE bar on top.
- Desktop: right-hand "Your seats" panel (poster, performance info, "N seats" tag, line items with remove, subtotal, "Add to cart →", "Seats are held for 10 minutes once added to your cart."). Mobile: the same content in a bottom sheet, plus zoom -/+ icon buttons and "Pinch or use the buttons to zoom the map."
- "Add to cart" while logged out: 401 sends the patron to login with `?redirect=`; selected seats stay in Pinia (lost on a full refresh, acceptable).
- Adding seats to the cart creates the hold. If the API says the seats are gone, show the seats-taken state (section 7).

### Cart
- Seat-hold banner with countdown, "Your cart / N tickets for 1 performance", performance card with line items (seat, section, price, remove), "Change seats", tickets subtotal.
- Info row (Running time / Arriving / Your tickets) and "Continue browsing What's on".
- Order summary: ticket lines, promo field + Apply (server validates; discount shown as its own line), Total, "Checkout →", exchange/refund note. Cart status values from the API: `ACTIVE`, `CHECKED_OUT`, `ABANDONED`.

### Checkout
- "Contact details" (Full name, Email, help "Your tickets and receipt are sent to this address.") and "Card payment" (Card number, Expiry MM / YY, CVC, Name on card), full-width "Pay $X", lock icon + "Payments are encrypted. Your card is charged in CAD.", and an Order summary with "Edit cart".
- "Pay $X" uses the total the API returns (ticket total minus promo discount).

### Confirmation
- Green check, "You're booked", "Thanks, {first name}. Your payment went through." Order number box (the order identifier the API returns). Ticket card: poster, title, date/time, venue, Seats / Section / Paid ("$X · card ending {last4}"). Buttons: "Add to calendar" (secondary, `.ics` generated from performance data) and "Back to events →" (primary), plus a link to My tickets. Doors, run-time and exchange note below if the API provides them.
- The Figma claims "mobile tickets are on their way to {email}" and shows a QR code. Do not show either unless the API returns a ticket code and confirms an email is sent.

## 6. API vs design conflicts (API wins)

| Area | Figma / old prompt | API | Do this |
|---|---|---|---|
| Venue | One Toronto venue | 6 Alberta venues, each with stages | Render venue, stage, city from data |
| Seat map | Premium / Standard / Balcony, 11 rows x 12 | Orchestra / Mezzanine / Balcony, rows A-C x seats 1-8 | Generate from API data |
| Prices | $68 / $52 / $38 | Price tiers resolved server-side | Use the API price per seat |
| Fee and tax | "$5.00 Order service fee", "HST (13%)" | No fee or tax column; Alberta has 5% GST, not 13% HST | Remove those lines unless the API returns them. Total caption is "CAD" only |
| Promo | "Promo or membership code" | `d_off` (dollars) or `p_off` (decimal 0-1, e.g. 0.10 = 10%), `active`, `expiry` | Server validates. Label the field "Promo code". Discount is its own line |
| Test card | Old prompt: `4242 4242 4242 4242` succeeds | Mock payment: `4545 4545 4545 4545` succeeds; any other card is declined | Use the API rule. The Figma decline example (ending 4242) is now just "any non-4545 card" |
| Hold | Frontend 10-minute countdown | `held_until` per seat | Countdown reads `held_until`; no local 10-minute timer |
| Status values | n/a | Upper-case everywhere | Compare against upper-case constants |
| Payment methods | Card only (Figma) vs PayPal / Apple Pay in the data | Mock card only | Build the card form only |
| Poster | Poster images | `EVENT.image` can be null | Styled placeholder: dark panel with the title, token colours |
| Elements with no known API field | Adult ticket type, "Centre block", "Few seats left", cast and creative team, director, age guidance, content notes, "Your visit" panel, doors time | Unknown | Show only if the API returns the field; otherwise drop |

## 7. Payment, error and recovery states

All messages are text + icon, never colour alone. Use this exact copy.

**Mock payment rules**
- The card number is sent only in the payment request. Never store it in Pinia, `localStorage` or logs. Never log the CVC. After submit show only the last 4 digits.
- **Client validation checks format only: digits, expected length (15 for Amex, 16 otherwise), valid expiry (not in the past), CVC length. Do not run a Luhn check.** `4545 4545 4545 4545` fails Luhn but is the valid mock card. The server decides approved or declined.

**Seats already taken** (add to cart or checkout when the API says the seats are gone)
- Desktop: modal over the dimmed seat map. Mobile: full-screen message.
- Red alert icon, title **"Those seats were just taken"**, body "Someone else selected these seats before your order was completed. You have not been charged."
- List of affected seats ("Row C, Seat 5 / Premium · $68.00" + red "No longer available").
- "Other seats are still open for {show} on {date} at {time}." and primary button **"Choose new seats →"**, which returns to the seat map with those seats removed and the map refreshed.

**Incorrect card details:** inline red errors under each failing field ("Card number is invalid", "Card has expired"). Keep everything typed and keep Pay available. Validate on blur and on submit, then focus the first invalid field. The card-number message depends on brand (16 digits, or 15 for Amex).

**Payment declined + recovery**

| State | Trigger | What the patron sees | Data kept | Focus |
|---|---|---|---|---|
| Failed | API declines | Banner **"Payment Declined"**: "Payment failed for the card ending in {last4}. You have not been charged, and your seats are still held. Try again, or pay with a different card." Buttons **Try again** / **Use a different card**. Form gains **Clear** (link) and **Cancel** (secondary) | Contact details, expiry, name on card. Card number masked `•••• •••• •••• 4242`. CVC cleared. Hold kept | Banner (`role="alert"`, `tabindex="-1"`) |
| Editing | Try again | Same form, ready for the CVC | As above | CVC field |
| Empty field | Pay with missing fields | Summary "Missing card details: Expiry, Security code" + inline errors | What was filled | First empty field |
| Invalid field | Pay with a bad value | Inline error | Typed values | That field |
| In progress | Pay pressed | Dialog **"Processing Payment"**, Pay button Loading, double-submit blocked | - | Dialog |
| Declined again | Second decline | Back to Failed | As Failed | Banner |
| Accepted | Approved | Go to Confirmation | - | Confirmation heading |
| Removed | Clear / Use a different card | All card fields emptied, status text "Card details cleared" (`role="status"`) | Contact details only | Card number |
| Leave guard | Cancel / Back to cart / browser back with unsaved card edits | Dialog **"Leave without paying?"**, **Stay** (primary) / **Leave** (secondary) | - | Stay returns to the trigger; Leave goes to Cart |

No edits means no guard. The payment decline response format (status code and body) is not confirmed; check the API contract.

**Seat hold expired** (no frame in the designs): when `held_until` passes, show a Banner error state: "Your seat hold has ended", explain the seats were released, offer "Choose seats again". Clear the cart items shown.

## 8. Page states (every data page)

- **Loading:** skeletons that match card shapes. Buttons disabled while a request is pending.
- **Empty:** message plus a next action (for example "No upcoming productions", "No tickets yet, browse events").
- **Error:** message plus a Retry button.
- **Forms:** inline field errors from 400/422; a general error banner otherwise.
- **Status pages:** `/403`, `/error`, and the 404 catch-all.

## 9. Responsive and accessibility

- Desktop container about 1248px max with about 96px side padding at 1440. Two-column pages: about 620-640px main + 280-400px right panel. Mobile frames are 390px with 16px side padding; everything stacks and right panels move below the main content (except the seat-selection bottom sheet). Add a tablet breakpoint (768-1024px).
- WCAG 2.2 AA. Text contrast 4.5:1 body / 3:1 large; non-text UI and focus indicators 3:1.
- **Fix from the Figma:** gray-500 muted text fails on tinted surfaces (rose-100 3.9:1, purple-100 4.0:1). On rose-100, purple-100 or red-200 backgrounds use `--colour-text-primary` for small text.
- Unavailable seats are disabled controls but need "unavailable" in their accessible name; the legend explains them.
- **Seat map keyboard model:** the whole map is one Tab stop (ARIA grid). Arrow keys move between seats, Enter/Space toggles, Home/End jump to row ends. Seat name: "Row C, Seat 5, Premium, $68, available / selected / unavailable". Announce "Your seats" changes in a polite live region.
- Touch targets at least 24x24 CSS px (icon buttons 44). Mobile seats in Figma are 20px, so use zoom or larger seats.
- Error banners use `role="alert"`; status messages use `role="status"`. Announce the countdown only at 2:00 and 0:30 left.
- Dialogs: focus trap, Esc closes (Esc = Stay on the leave guard), restore focus.
- One `h1` per page, landmarks (`header`, `nav`, `main`, `footer`), always-visible labels. Card fields: `autocomplete` (`cc-number`, `cc-exp`, `cc-csc`, `cc-name`, `name`, `email`) and `inputmode="numeric"`.
- Respect `prefers-reduced-motion`.

## 10. Content and formatting

- Currency is CAD, `en-CA` locale: `$68.00` in line items, "From $38 CAD" on cards.
- Dates: "Sat, Oct 17 · 7:30 pm", "Oct 16 – Nov 8, 2026". Lowercase "pm".
- Sentence case for headings and buttons ("Payment Declined" is the one exception).
- Forward buttons end with a "→" icon hidden from screen readers.
- No lorem ipsum.

## 11. Admin pages (under `/admin`, role `STAFF` or `ADMIN`)

Admin uses `shared.css` sizing and its own palette (TBD).

| Page | Route | Notes |
|---|---|---|
| Login | `/admin/login` | No register page |
| Events list | `/admin/event` | Edit buttons |
| Create / edit event | `/admin/event/create`, `/admin/event/[eventId]/edit` | Edit reuses the Create form |
| Performances | `/admin/event/[eventId]/performance`, `.../create`, `.../[performanceId]/edit` | Same list/create/edit flow, scoped to the event |
| Register staff | `/admin/staff/register` | `ADMIN` role only |
| Patron support | `/admin/patron`, `/admin/patron/[patronId]` | Search list plus text bar for patron accounts; open one to add tickets or edit the account |
| Email list | `/admin/email-list` | Patrons subscribed to emails |
| Orders | `/admin/order` | Filter by payment status: paid / unpaid |
| Promotion codes | `/admin/promotion`, `.../create`, `.../[id]/edit` | Full CRUD; list shows active and deactivated |
| Genres | `/admin/genre`, `.../create`, `.../[id]/edit` | Full CRUD |
| Reviews | `/admin/review` | All venue reviews |

## 12. Open questions (do not guess)

1. **Header and footer content:** "Your visit", "About us", the search field, the account menu, and the footer address/tagline. Default until answered: nav links go to static placeholder pages, search is hidden, the account icon opens a menu (My account, My tickets, Payment history, Review, Log out; Login / Register when logged out), footer text comes from venue data or config.
2. **Fee and tax:** confirm the API will not return a service fee or GST. Default: no lines.
3. **Section name mapping:** Orchestra / Mezzanine / Balcony onto the three tints in API order (default), or rename?
4. **Contact details on checkout:** are Full name and Email sent to the API, or read-only from the logged-in account? Default: prefilled from `/me`, editable, sent if the API accepts them.
5. **Decline response format** (status code and body) and the exact "seats taken" status code.
6. **Patron Support "add tickets":** full seat-selection flow, or a simpler form?
7. **Review fields** (rating? title? body?) and whether admins can delete reviews.
8. **Staff and patron accounts overlap** (every staff member also has a patron account): can staff log into the patron site with the same cookie?
9. **Admin palette** and the OpenAPI location.

## 13. Done means

- Every patron page works at 390, about 768 and 1440 widths, compared against the reference images.
- Every state in section 7 is reachable through the mock payment (4545 card = success, anything else = decline) or a dev-only toggle.
- No raw hex values or primitive tokens inside components (grep and show the result).
- Keyboard-only run-through of the full flow (list, details, seats, cart, checkout, decline, recover, confirmation) with no traps and a visible focus ring throughout.
- Short README section: routes, where tokens live, how to trigger each error state, open questions.
