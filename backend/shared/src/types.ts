export const Roles = { PATRON: 'PATRON', STAFF: 'STAFF', ADMIN: 'ADMIN' } as const
export const SeatStatuses = { AVAILABLE: 'AVAILABLE', HELD: 'HELD', SOLD: 'SOLD', UNAVAILABLE: 'UNAVAILABLE' } as const
export const EventStatuses = { ACTIVE: 'ACTIVE' } as const
export const PerformanceStatuses = { SCHEDULED: 'SCHEDULED' } as const

export interface User { id: number; firstName: string; lastName: string; email: string; role: string }
export interface Genre { id: number; name: string; active: boolean }
export interface EventSummary { id: number; title: string; description: string; status: string; liveDate: string; genres: string[] }
export interface Performance { id: number; eventId: number; stageId: number; dateTime: string; status: string; filled: boolean }
export interface EventDetail extends EventSummary { performances: Performance[] }
export interface PerformanceSeat { id: number; seatId: number; row: string; seatNumber: number; status: string; heldUntil: string | null; price: number }
export interface HeldSeat { performanceSeatId: number; seatId: number; row: string; seatNumber: number; price: number; heldUntil: string }
export interface Hold { id: number; performanceId: number; heldUntil: string; seats: HeldSeat[] }
export interface OrderItem { performanceSeatId: number; priceAtPurchase: number }
export interface Order { id: number; status: string; totalAmount: number; dateTime: string; paymentReference: string; items: OrderItem[] }
export interface Review { id: number; venueId: number; personId: number; title: string; body: string; rating: number }
export interface PromoCode { id: number; code: string; dOff: number | null; pOff: number | null; active: boolean; expiryDate: string }
export interface Patron { id: number; firstName: string; lastName: string; email: string; preferences: string; pointsBalance: number }
