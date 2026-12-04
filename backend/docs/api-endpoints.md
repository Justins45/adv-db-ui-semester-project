# API endpoints

All routes below are relative to the application host. JSON names use the API's camel-case serialization. `—` means no JSON body or response body. Protected routes require `Authorization: Bearer <token>`; the role requirements are stated per route. `ProblemDetails` examples show the fields guaranteed by the endpoint; framework validation errors may include an `errors` object.

## Contents

- [Catalogue](#catalogue)
  - [List events](#get-apievents)
  - [Get event](#get-apieventsid)
  - [Get event image](#get-apieventsidimage)
  - [List genres](#get-apigenres)
  - [Get performance](#get-apiperformancesid)
  - [List performance seats](#get-apiperformancesidseats)
- [Authentication and account](#authentication-and-account)
  - [Register](#post-apiauthregister)
  - [Login](#post-apiauthlogin)
  - [Current user](#get-apiauthme)
  - [Request password reset](#post-apiauthpassword-resetrequest)
  - [Confirm password reset](#post-apiauthpassword-resetconfirm)
  - [Join email list](#post-apiaccountemail-list)
  - [Leave email list](#delete-apiaccountemail-list)
  - [Get preferences](#get-apipatronsmepreferences)
  - [Replace preferences](#patch-apipatronsmepreferences)
- [Holds](#holds)
  - [Create hold](#post-apiperformancesperformanceidholds)
  - [Get current hold](#get-apiholdscurrent)
  - [Delete hold](#delete-apiholdsid)
- [Orders](#orders)
  - [Checkout](#post-apiorders)
  - [List orders](#get-apiorders)
  - [Get order](#get-apiordersid)
- [Administration](#administration)
  - [Create event](#post-apiadminevents)
  - [Update event](#put-apiadmineventsid)
  - [Delete event](#delete-apiadmineventsid)
  - [Create genre](#post-apiadmingenres)
  - [Update genre](#put-apiadmingenresid)
  - [Delete genre](#delete-apiadmingenresid)
  - [Create performer](#post-apiadminperformers)
  - [Delete performer](#delete-apiadminperformersid)
  - [Create venue](#post-apiadminvenues)
  - [Create stage](#post-apiadminstages)
  - [Create section](#post-apiadminsections)
  - [Add seats](#post-apiadminsectionsidseats)
  - [Create performance](#post-apiadminperformances)
  - [Change person role](#put-apiadminpeopleidrole)
  - [List patrons](#get-apiadminpatrons)
  - [Change patron points](#post-apiadminpatronsidpoints)
  - [List promo codes](#get-apiadminpromo-codes)
  - [Create promo code](#post-apiadminpromo-codes)
  - [Update promo code](#put-apiadminpromo-codesid)
  - [Delete promo code](#delete-apiadminpromo-codesid)
- [Reviews](#reviews)
  - [List reviews](#get-apireviews)
  - [Get review](#get-apireviewsid)
  - [Create review](#post-apireviews)
  - [Update review](#put-apireviewsid)
  - [Delete review](#delete-apireviewsid)
- [Logs](#logs)
  - [Audit log collection](#audit-log-collection)
  - [Audit log item](#audit-log-item)
  - [Audit counts](#get-apilogsaudit-counts)
  - [Recent audit logs](#get-apilogsaudit-recent)
  - [Permission change collection](#permission-change-collection)
  - [Permission change item](#permission-change-item)
  - [Performance status collection](#performance-status-collection)
  - [Performance status item](#performance-status-item)
  - [Error log collection](#error-log-collection)
  - [Error log item](#error-log-item)
  - [Login history collection](#login-history-collection)
  - [Login history item](#login-history-item)

## Catalogue

### `GET /api/events`

Query: `page` (default 1), `pageSize` (default 20, clamped 1–100), optional `search`, optional `genreId`.

Request body: —

Success `200`:
```json
[{"id":12,"title":"Example","description":"An event","status":"ACTIVE","liveDate":"2026-11-20T19:00:00Z","genres":["Drama"]}]
```

Errors: no endpoint-specific error status.

### `GET /api/events/{id}`

Request body: —

Success `200`:
```json
{"id":12,"title":"Example","description":"An event","status":"ACTIVE","liveDate":"2026-11-20T19:00:00Z","genres":["Drama"],"performances":[{"id":31,"dateTime":"2026-12-01T19:00:00Z","status":"SCHEDULED","stageId":2,"filled":false}]}
```

Errors: `404` when the event does not exist or is not `ACTIVE`.

### `GET /api/events/{id}/image`

Request body: —

Success `200`: binary image (`application/octet-stream`), not JSON.

Errors: `404` when no active event image is found.

### `GET /api/genres`

Request body: —

Success `200`:
```json
[{"id":3,"name":"Drama","active":true}]
```

Errors: no endpoint-specific error status.

### `GET /api/performances/{id}`

Request body: —

Success `200`:
```json
{"id":31,"eventId":12,"stageId":2,"dateTime":"2026-12-01T19:00:00Z","status":"SCHEDULED","filled":false}
```

Errors: `404` when the performance does not exist.

### `GET /api/performances/{id}/seats`

Request body: —

Success `200`:
```json
[{"id":91,"seatId":17,"row":"A","seatNumber":1,"status":"AVAILABLE","heldUntil":null,"price":45.00}]
```

Errors: `404` when the performance does not exist. An existing performance with no seats returns `200 []`.

## Authentication and account

### `POST /api/auth/register`

Request:
```json
{"firstName":"Avery","lastName":"Lee","email":"avery@example.ca","phone":"+14035550123","password":"example-password"}
```

Success `201`:
```json
{"id":101,"email":"avery@example.ca"}
```

Errors: `409` when registration conflicts with an existing account; `400` for invalid request fields.

### `POST /api/auth/login`

Request:
```json
{"email":"avery@example.ca","password":"example-password"}
```

Success `200`:
```json
{"id":101,"email":"avery@example.ca","role":"PATRON","token":"<jwt>"}
```

Errors: `401` for invalid credentials; `400` for invalid request fields; `429` when the auth rate limit is exceeded.

### `GET /api/auth/me`

Requires authentication. Request body: —

Success `200`:
```json
{"id":101,"firstName":"Avery","lastName":"Lee","email":"avery@example.ca","role":"PATRON"}
```

Errors: `401` when unauthenticated; `404` if the authenticated person no longer exists.

### `POST /api/auth/password-reset/request`

Request:
```json
{"email":"avery@example.ca"}
```

Success `202`:
```json
{"message":"If the account exists, reset instructions were sent."}
```

Errors: `400` for invalid request fields; `429` when the auth rate limit is exceeded.

### `POST /api/auth/password-reset/confirm`

Request:
```json
{"email":"avery@example.ca","token":"<reset-token>","newPassword":"new-example-password"}
```

Success `204`: —

Errors: `400` for invalid/expired reset token or invalid request fields; `429` when the auth rate limit is exceeded.

### `POST /api/account/email-list`

Requires authentication. Request body: —

Success `204`: — (idempotently joins the list).

Errors: `401` when unauthenticated.

### `DELETE /api/account/email-list`

Requires authentication. Request body: —

Success `204`: — (idempotently leaves the list).

Errors: `401` when unauthenticated.

### `GET /api/patrons/me/preferences`

Requires `PATRON`, `STAFF`, or `ADMIN`. Request body: —

Success `200`: preferences JSON object, for example:
```json
{"accessibility":{"wheelchair_accessible":true},"genres":["Drama"]}
```

Errors: `401` when unauthenticated; `403` for a disallowed role; `404` if preferences are unavailable for the current patron.

### `PATCH /api/patrons/me/preferences`

Requires `PATRON`, `STAFF`, or `ADMIN`. Request:
```json
{"accessibility":{"wheelchair_accessible":true},"genres":["Drama"]}
```

Success `204`: —

Errors: `400` for invalid preferences; `401` when unauthenticated; `403` for a disallowed role; `404` if the patron does not exist.

## Holds

### `POST /api/performances/{performanceId}/holds`

Requires `PATRON`, `STAFF`, or `ADMIN`. Request:
```json
{"seatIds":[17,18]}
```

Success `200`:
```json
{"id":44,"performanceId":31,"heldUntil":"2026-11-20T19:10:00Z","seats":[{"performanceSeatId":91,"seatId":17,"row":"A","seatNumber":1,"price":45.00,"heldUntil":"2026-11-20T19:10:00Z"}]}
```

Errors: `400` for invalid request fields; `401` when unauthenticated; `403` for a disallowed role; `404` when the performance is missing; `409` when requested seats cannot be held.

### `GET /api/holds/current`

Requires `PATRON`, `STAFF`, or `ADMIN`. Request body: —

Success `200`: same JSON shape as create hold; `204` with no body when there is no current hold.

Errors: `401` when unauthenticated; `403` for a disallowed role.

### `DELETE /api/holds/{id}`

Requires `PATRON`, `STAFF`, or `ADMIN`. Request body: —

Success `204`: —

Errors: `401` when unauthenticated; `403` for a disallowed role; `404` when the hold does not exist or is not owned by the caller.

## Orders

### `POST /api/orders`

Requires `PATRON`, `STAFF`, or `ADMIN`. Optional header: `Idempotency-Key: <key>`.

Request:
```json
{"method":"CREDIT_CARD","cardNumber":"4545 4545 4545 4545","promoCode":"SAVE15"}
```

Success `200`:
```json
{"id":81,"status":"PAID","totalAmount":76.50,"dateTime":"2026-11-20T19:00:00Z","paymentReference":"mock-abc123","items":[{"performanceSeatId":91,"priceAtPurchase":45.00}]}
```

Errors: `400` for checkout conflicts; `401` when unauthenticated; `403` for a disallowed role; `402` when mock payment is declined; `409` for a concurrency conflict.

### `GET /api/orders`

Requires `PATRON`, `STAFF`, or `ADMIN`. Request body: —

Success `200`:
```json
[{"id":81,"status":"PAID","totalAmount":76.50,"dateTime":"2026-11-20T19:00:00Z","paymentReference":"mock-abc123","items":[{"performanceSeatId":91,"priceAtPurchase":45.00}]}]
```

Errors: `401` when unauthenticated; `403` for a disallowed role.

### `GET /api/orders/{id}`

Requires `PATRON`, `STAFF`, or `ADMIN`. Request body: —

Success `200`: one order with the same shape as the list item above.

Errors: `401` when unauthenticated; `403` for a disallowed role; `404` when the order does not exist or is not visible to the caller.

## Administration

All routes in this section require the `ADMIN` role.

### `POST /api/admin/events`

Request:
```json
{"title":"Example","description":"An event","status":"ACTIVE","liveDate":"2026-11-20T19:00:00Z","image":null,"genreIds":[3]}
```

Success `201`: `{"id":12}`. Errors: `400` for invalid request fields or a referenced genre that does not exist; `401` unauthenticated; `403` wrong role.

### `PUT /api/admin/events/{id}`

Request: same fields as create event.

Success `204`: —. Errors: `401` unauthenticated; `403` wrong role; `404` event not found; `400` if a referenced genre is invalid (reported by the global exception handler).

### `DELETE /api/admin/events/{id}`

Request body: —. Success `204`: —. Errors: `401` unauthenticated; `403` wrong role; `404` event not found.

### `POST /api/admin/genres`

Request: `{"name":"Drama","active":true}`

Success `201`: `{"id":3,"name":"Drama","active":true}`. Errors: `400` invalid request fields; `401` unauthenticated; `403` wrong role.

### `PUT /api/admin/genres/{id}`

Request: same fields as create genre. Success `204`: —. Errors: `401` unauthenticated; `403` wrong role; `404` genre not found.

### `DELETE /api/admin/genres/{id}`

Request body: —. Success `204`: —. Errors: `401` unauthenticated; `403` wrong role; `404` genre not found.

### `POST /api/admin/performers`

Request: `{"firstName":"Avery","lastName":"Lee","email":"avery@example.ca","phone":"+14035550123","performerRole":"Actor"}`

Success `201`: `{"id":101}`. Errors: `400` invalid request fields; `401` unauthenticated; `403` wrong role; `409` email or phone already exists.

### `DELETE /api/admin/performers/{id}`

Request body: —. Success `204`: —. Errors: `401` unauthenticated; `403` wrong role; `404` performer not found.

### `POST /api/admin/venues`

Request: `{"name":"Main Theatre","address":"100 Main St","city":"Calgary","province":"AB","postalCode":"T2P 1J9"}`

Success `201`: `{"id":1}`. Errors: `400` invalid request fields; `401` unauthenticated; `403` wrong role.

### `POST /api/admin/stages`

Request: `{"venueId":1,"name":"Main Stage"}`

Success `201`: `{"id":2}`. Errors: `400` venue missing or invalid request fields; `401` unauthenticated; `403` wrong role.

### `POST /api/admin/sections`

Request: `{"stageId":2,"name":"Orchestra"}`

Success `201`: `{"id":4}`. Errors: `400` stage missing or invalid request fields; `401` unauthenticated; `403` wrong role.

### `POST /api/admin/sections/{id}/seats`

Request: `{"seats":[{"row":"A","seatNumber":1},{"row":"A","seatNumber":2}]}`

Success `201`:
```json
[{"id":17,"row":"A","seatNumber":1},{"id":18,"row":"A","seatNumber":2}]
```

Errors: `400` invalid request fields; `401` unauthenticated; `403` wrong role; `404` section not found.

### `POST /api/admin/performances`

Request:
```json
{"eventId":12,"stageId":2,"dateTime":"2026-12-01T19:00:00Z","status":"SCHEDULED","pricesBySection":{"4":45.00,"5":35.00},"performerIds":[101]}
```

Success `201`: `{"id":31}`. Errors: `400` event/stage/section/performer invalid, or a section price missing; `401` unauthenticated; `403` wrong role.

### `PUT /api/admin/people/{id}/role`

Request: `{"role":"STAFF","assignedVenue":1}` (`assignedVenue` must identify a venue for `STAFF`/`ADMIN`; `PATRON` can omit it).

Success `204`: —. Errors: `400` invalid person/role or missing/nonexistent assigned venue; `401` unauthenticated; `403` wrong role.

### `GET /api/admin/patrons`

Optional query: `wheelchair=true`.

Request body: —. Success `200`:
```json
[{"id":101,"firstName":"Avery","lastName":"Lee","email":"avery@example.ca","preferences":"{}","pointsBalance":0}]
```

Errors: `401` unauthenticated; `403` wrong role.

### `POST /api/admin/patrons/{id}/points`

Request: `{"amount":10}` (negative values subtract points).

Success `204`: —. Errors: `400` patron missing or resulting balance would be negative; `401` unauthenticated; `403` wrong role.

### `GET /api/admin/promo-codes`

Request body: —. Success `200`:
```json
[{"id":7,"code":"SAVE15","dOff":null,"pOff":0.15,"active":true,"expiryDate":"2026-12-31T23:59:59Z"}]
```

Errors: `401` unauthenticated; `403` wrong role.

### `POST /api/admin/promo-codes`

Request:
```json
{"code":"SAVE15","dOff":null,"pOff":0.15,"active":true,"expiryDate":"2026-12-31T23:59:59Z"}
```

Exactly one of `dOff` or `pOff` must be supplied. `pOff` is a fraction from 0 to 1.

Success `201`: promo code object, same shape as list item. Errors: `400` invalid request or discount combination; `401` unauthenticated; `403` wrong role.

### `PUT /api/admin/promo-codes/{id}`

Request: same as create promo code. Success `204`: —. Errors: `400` invalid request or discount combination; `401` unauthenticated; `403` wrong role; `404` promo code not found.

### `DELETE /api/admin/promo-codes/{id}`

Request body: —. Success `204`: —. Errors: `401` unauthenticated; `403` wrong role; `404` promo code not found.

## Reviews

### `GET /api/reviews`

Request body: —. Success `200`:
```json
[{"id":5,"venueId":1,"personId":101,"title":"A great night","body":"Wonderful performance.","rating":5}]
```

Errors: no endpoint-specific error status.

### `GET /api/reviews/{id}`

Request body: —. Success `200`: one review with the same shape as the list item.

Errors: `404` review not found.

### `POST /api/reviews`

Requires `PATRON`, `STAFF`, or `ADMIN`. Request: `{"venueId":1,"title":"A great night","body":"Wonderful performance.","rating":5}`

Success `201`: review object including generated `id` and authenticated `personId`.

Errors: `400` invalid rating, missing venue, or invalid request fields; `401` unauthenticated; `403` wrong role.

### `PUT /api/reviews/{id}`

Requires `PATRON`, `STAFF`, or `ADMIN`. Request: same as create review.

Success `200`: updated review object. Errors: `400` invalid rating/venue/request; `401` unauthenticated; `403` wrong role or review belongs to another person; `404` review not found.

### `DELETE /api/reviews/{id}`

Requires `PATRON`, `STAFF`, or `ADMIN`. Request body: —. Success `204`: —.

Errors: `401` unauthenticated; `403` wrong role or review belongs to another person; `404` review not found.

## Logs

Logs routes use Firestore documents. The request body fields shown below are the JSON fields accepted by each corresponding log request. Created/updated responses add an integer `id`; list endpoints return arrays. Timestamp values are ISO-8601 UTC strings. The app's global auth configuration does not attach an authorization requirement to these routes.

### Audit log collection

#### `GET /api/logs/audit?limit=50`

Request body: —. Success `200`: array of audit log documents. Errors: `400` for invalid `limit` (allowed 1–200).

#### `POST /api/logs/audit`

Request:
```json
{"staffId":2,"tableName":"orders","recordId":8879,"action":"UPDATE","changes":{"old":{"status":"PENDING"},"new":{"status":"PAID"}},"context":{"ip_address":"192.0.2.15","source":"api"},"tags":["orders","update"]}
```

Success `201`: same document with generated `id` and `changedAt`. Errors: `400` for invalid request fields.

### Audit log item

#### `GET /api/logs/audit/{id}`

Request body: —. Success `200`: one audit log document. Errors: `404` if missing.

#### `PUT /api/logs/audit/{id}`

Request: same fields as `POST /api/logs/audit`. Success `200`: updated document. Errors: `404` if missing; `400` for invalid request fields.

#### `DELETE /api/logs/audit/{id}`

Request body: —. Success `204`: —. Errors: `404` if missing.

### `GET /api/logs/audit-counts`

Request body: —. Success `200`: `{"insert":9,"update":45,"delete":6}`. Errors: no endpoint-specific status.

### `GET /api/logs/audit-recent?daysAgo=7`

`daysAgo` range: 1–365. Request body: —. Success `200`: array of audit log documents. Errors: `400` for invalid query value.

### Permission change collection

#### `GET /api/logs/permission-changes?limit=50`

Request body: —. Success `200`: array of permission change documents. Errors: `400` for invalid `limit` (allowed 1–200).

#### `POST /api/logs/permission-changes`

Request: `{"personId":101,"changedBy":2,"oldRole":1,"newRole":2}`

Success `201`: same fields plus generated `id` and `dateTime`. Errors: `400` for invalid request fields.

### Permission change item

#### `GET /api/logs/permission-changes/{id}`

Request body: —. Success `200`: one permission change document. Errors: `404` if missing.

#### `PUT /api/logs/permission-changes/{id}`

Request: same fields as `POST /api/logs/permission-changes`. Success `200`: updated document. Errors: `404` if missing; `400` for invalid request fields.

#### `DELETE /api/logs/permission-changes/{id}`

Request body: —. Success `204`: —. Errors: `404` if missing.

### Performance status collection

#### `GET /api/logs/performance-status?limit=50`

Request body: —. Success `200`: array of performance status documents. Errors: `400` for invalid `limit` (allowed 1–200).

#### `POST /api/logs/performance-status`

Request: `{"performanceId":31,"changedBy":2,"oldStatus":"DRAFT","newStatus":"SCHEDULED"}`

Success `201`: same fields plus generated `id` and `dateTime`. Errors: `400` for invalid request fields.

### Performance status item

#### `GET /api/logs/performance-status/{id}`

Request body: —. Success `200`: one performance status document. Errors: `404` if missing.

#### `PUT /api/logs/performance-status/{id}`

Request: same fields as `POST /api/logs/performance-status`. Success `200`: updated document. Errors: `404` if missing; `400` for invalid request fields.

#### `DELETE /api/logs/performance-status/{id}`

Request body: —. Success `204`: —. Errors: `404` if missing.

### Error log collection

#### `GET /api/logs/errors?limit=50`

Request body: —. Success `200`: array of error log documents. Errors: `400` for invalid `limit` (allowed 1–200).

#### `POST /api/logs/errors`

Request: `{"message":"Example failure","stackTrace":"<stack trace>","source":"TheaterApi","context":{"path":"/api/orders"}}`

Success `201`: same fields plus generated `id` and `dateTime`. Errors: `400` for invalid request fields.

### Error log item

#### `GET /api/logs/errors/{id}`

Request body: —. Success `200`: one error log document. Errors: `404` if missing.

#### `PUT /api/logs/errors/{id}`

Request: same fields as `POST /api/logs/errors`. Success `200`: updated document. Errors: `404` if missing; `400` for invalid request fields.

#### `DELETE /api/logs/errors/{id}`

Request body: —. Success `204`: —. Errors: `404` if missing.

### Login history collection

#### `GET /api/logs/login-history?limit=50`

Request body: —. Success `200`: array of login history documents. Errors: `400` for invalid `limit` (allowed 1–200).

#### `POST /api/logs/login-history`

Request: `{"personId":101,"ipAddress":"192.0.2.15","success":true}`

Success `201`: same fields plus generated `id` and `timestamp`. Errors: `400` for invalid request fields.

### Login history item

#### `GET /api/logs/login-history/{id}`

Request body: —. Success `200`: one login history document. Errors: `404` if missing.

#### `PUT /api/logs/login-history/{id}`

Request: same fields as `POST /api/logs/login-history`. Success `200`: updated document. Errors: `404` if missing; `400` for invalid request fields.

#### `DELETE /api/logs/login-history/{id}`

Request body: —. Success `204`: —. Errors: `404` if missing.
