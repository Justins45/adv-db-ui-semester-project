# Un-completed / delayed work

This UI uses only routes and fields documented by the current API. The items below need an API contract or design decision before they can be finished without making up behavior.

## Blocked by the current API

- **Cookie authentication across the two apps:** `POST /api/auth/login` returns a JWT in its JSON body. The API does not set or read an httpOnly cookie, and configured CORS does not enable credentials. The apps currently use the documented bearer token in per-app `sessionStorage`; users sign in separately in each app. To share a cookie, the API needs to issue and accept one and enable credentialed CORS for the local origins. `GET /api/auth/me` is called on app load; its 401 is treated as logged out.
- **Full cart and checkout summary:** the API exposes one current hold and checkout. It has no cart read/update, per-seat remove, pre-checkout total, promo validation, or fee/tax endpoint. The cart can only release the entire hold. The UI does not show a calculated total or a promo discount before the server returns the paid order.
- **Checkout contact and full card form:** `/api/orders` accepts payment method, card number, and optional promo code only. There are no API fields for checkout name/email, card expiry, or CVC, so those fields are omitted. Client card-number validation checks digits and length only; the server determines approval. The card value is kept only in the live form and sent in the checkout request.
- **Ticket details and delivery:** orders return performance-seat record IDs and purchase prices, but there is no ticket endpoint, seat row/number in the order, venue/event/performance detail in the order response, email delivery confirmation, ticket code, or QR code. “My tickets” is therefore an order list, and confirmation displays only order fields the API returns.
- **Seat-map structure:** performance seats return row, seat number, status, hold expiry, and price. There is no section name, section ordering, aisle, stage geometry, or coordinates. The map renders the returned seats in a basic grid; the design’s section blocks/tints, named sections, row aisles, and mapped venue layout are delayed until the API exposes that data. No seat names or prices are hardcoded.
- **Patron account fields:** `/api/auth/me` returns name, email, and role only. Preferences are editable as API JSON, and email-list join/leave works, but there is no subscription-status read endpoint or account update endpoint.
- **Admin event/genre lists:** the API has no admin event list. `GET /api/events` only returns public active events. `GET /api/genres` only returns active genres. Inactive records cannot be browsed in these screens, and inactive event detail may return 404.
- **Staff permissions:** the API contract says every `/api/admin/*` endpoint requires `ADMIN`, although the UI requirements allow both `STAFF` and `ADMIN` into the staff app. A `STAFF` user can sign in and browse public events, but admin data and mutations return 403. Supporting staff workflows requires the API to grant specific routes to `STAFF`.
- **Performance management:** the API can create a performance but has no list-by-event, update, or delete performance endpoint. It also has no venue/stage/section/performer list endpoints, so the UI cannot provide lookup-driven setup or a full edit flow. Performance creation currently requires IDs and section-price JSON from an operator who already knows those IDs.
- **Staff registration and role lookup:** the API can change a known person’s role but has no people search, staff creation, or admin lookup by person ID. A registration screen cannot safely be completed.
- **Password-reset delivery:** the API accepts a reset token for confirmation, but its mock email sender does not expose the token to a user. The UI can request and confirm a reset when a token is supplied, but a real recoverable flow needs the documented token-delivery behavior to be available.
- **Patron support:** the API lists patrons and allows point changes only. It has no patron detail, profile editing, ticket assignment, or staff-created order/hold endpoint.
- **Admin email list and orders:** there is no endpoint listing email-list subscribers or all orders for staff. `GET /api/orders` returns only the authenticated person’s orders.
- **Review moderation:** admins can list reviews, but update/delete endpoints enforce ownership and there is no moderation override. The admin UI cannot delete another person’s review.
- **Venue-derived content:** there is no venue detail/lookup endpoint or fields for address, footer tagline, “Your visit,” running time, doors time, age guidance, cast/creative credits, or content notes. Those design elements are omitted.
- **Design references:** the repository did not contain `design-reference/` images, so the desktop/mobile visual comparison is delayed until those are available.
- **API deployment URL and CORS origins:** the frontend defaults to `https://localhost:5045/api`, but the local API must be configured with both Vite origins (`http://localhost:5173` and `http://localhost:5174`) under `Cors:AllowedOrigins`. Production URL and OpenAPI location are not stated in the docs.

## Delayed accessibility and visual checks

- A keyboard-only end-to-end patron run requires a running API with development data, a logged-in test account, and a held-seat concurrency scenario. This environment has not been used to exercise those server-backed states.
- The seat selector currently uses native focusable buttons; the requirements’ single-tab-stop ARIA grid with arrow/Home/End navigation is not implemented yet.
- The countdown updates once per second but does not yet limit screen-reader announcements to the specified 2:00 and 0:30 thresholds.
- After a reload, an expired hold may already produce `204` from `GET /api/holds/current`; that response does not identify the expired performance, so the UI cannot offer a specific “choose seats again” destination in that case.
- The requirements call for focus-managed dialogs for processing payment and unsaved checkout navigation. The current API-backed page uses inline status/error messages and does not yet implement those dialogs.
- Responsive CSS is in place for narrow screens, but the stated 390/768/1440 comparison cannot be completed without the missing design frames and browser run-through.

## Payment state triggers supported by the current API

- **Success:** enter `4545 4545 4545 4545` and submit. The API decides approval and returns the paid order.
- **Decline:** enter any other correctly formatted 15/16 digit card number and submit. The API returns 402; the UI shows the last four digits and keeps the current hold if it remains valid.
- **Empty/invalid number:** submit empty (native required validation) or a number with the wrong digit count (inline validation). No Luhn check runs.
- **Seats taken:** another user must acquire a selected seat before hold creation (409), or checkout must encounter a concurrency conflict (409). Refreshing the seat data follows a hold conflict.
- **Hold expired:** wait until the API-provided `heldUntil` time passes. The UI countdown ends and offers a return to the corresponding performance seat map when that performance can still be loaded.
