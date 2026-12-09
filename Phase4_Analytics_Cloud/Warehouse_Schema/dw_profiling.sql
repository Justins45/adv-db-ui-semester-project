-- =============================================================================
-- dw_profiling.sql - look for problems in the SOURCE data before (and after) loading.
-- Run as one statement.
-- =============================================================================
SELECT category, issue, affected_rows
FROM (
    VALUES
    -- Orders / payments
    (1,  'orders',  'orders with no payment row (excluded from the fact)',
         (SELECT COUNT(*) FROM "ORDER" o
          WHERE NOT EXISTS (SELECT 1 FROM payment p WHERE p.order_id = o.id))),
    (2,  'orders',  'carts with more than one order (would duplicate tickets)',
         (SELECT COUNT(*) FROM (SELECT cart_id FROM "ORDER" GROUP BY cart_id HAVING COUNT(*) > 1) x)),
    (3,  'orders',  'orders whose cart has no items',
         (SELECT COUNT(*) FROM "ORDER" o
          WHERE NOT EXISTS (SELECT 1 FROM cart_item ci WHERE ci.cart_id = o.cart_id))),
    (4,  'orders',  'orders placed after the performance started',
         (SELECT COUNT(DISTINCT o.id)
          FROM "ORDER" o
          JOIN cart_item ci        ON ci.cart_id = o.cart_id
          JOIN ticket t            ON t.id = ci.ticket_id
          JOIN performance_seat ps ON ps.id = t.performance_seat_id
          JOIN performance p       ON p.id = ps.performance_id
          WHERE o.date_time > p.date_time)),
    (5,  'orders',  'orders dated in the future',
         (SELECT COUNT(*) FROM "ORDER" WHERE date_time > NOW())),
    (6,  'payments','payment amount differs from the tickets'' list-price total on orders with NO promo',
         (SELECT COUNT(*) FROM (
              SELECT p.order_id
              FROM payment p
              JOIN "ORDER" o    ON o.id = p.order_id
              JOIN cart_item ci ON ci.cart_id = o.cart_id
              JOIN ticket t     ON t.id = ci.ticket_id
              WHERE o.promo_code_id IS NULL
              GROUP BY p.order_id, p.amount
              HAVING p.amount <> SUM(t.price)) x)),

    -- Tickets / seats
    (7,  'tickets', 'tickets not in any cart',
         (SELECT COUNT(*) FROM ticket t
          WHERE NOT EXISTS (SELECT 1 FROM cart_item ci WHERE ci.ticket_id = t.id))),
    (8,  'tickets', 'tickets in a cart that never became an order',
         (SELECT COUNT(*) FROM ticket t
          JOIN cart_item ci ON ci.ticket_id = t.id
          WHERE NOT EXISTS (SELECT 1 FROM "ORDER" o WHERE o.cart_id = ci.cart_id))),
    (9,  'seats',   'performance seats marked SOLD with no ticket',
         (SELECT COUNT(*) FROM performance_seat ps
          WHERE ps.status = 'SOLD'
            AND NOT EXISTS (SELECT 1 FROM ticket t WHERE t.performance_seat_id = ps.id))),
    (10, 'seats',   'tickets whose seat is not marked SOLD',
         (SELECT COUNT(*) FROM ticket t
          JOIN performance_seat ps ON ps.id = t.performance_seat_id
          WHERE ps.status <> 'SOLD')),
    (11, 'seats',   'performances with no performance_seat rows',
         (SELECT COUNT(*) FROM performance p
          WHERE NOT EXISTS (SELECT 1 FROM performance_seat ps WHERE ps.performance_id = p.id))),

    -- Promo codes
    (12, 'promos',  'promo codes with neither d_off nor p_off',
         (SELECT COUNT(*) FROM promo_code WHERE d_off IS NULL AND p_off IS NULL)),
    (13, 'promos',  'promo codes with both d_off and p_off',
         (SELECT COUNT(*) FROM promo_code WHERE d_off IS NOT NULL AND p_off IS NOT NULL)),
    (14, 'promos',  'orders using an inactive or expired promo code',
         (SELECT COUNT(*) FROM "ORDER" o
          JOIN promo_code pc ON pc.id = o.promo_code_id
          WHERE NOT pc.active OR (pc.expiry_date IS NOT NULL AND pc.expiry_date < o.date_time))),

    -- Events / genres
    (15, 'events',  'events with no genre (loaded as UNKNOWN)',
         (SELECT COUNT(*) FROM event e
          WHERE NOT EXISTS (SELECT 1 FROM event_genre eg WHERE eg.event_id = e.id))),
    (16, 'events',  'events with more than one genre (needs the bridge weights)',
         (SELECT COUNT(*) FROM (SELECT event_id FROM event_genre GROUP BY event_id HAVING COUNT(*) > 1) x)),
    (17, 'events',  'events with no performances',
         (SELECT COUNT(*) FROM event e
          WHERE NOT EXISTS (SELECT 1 FROM performance p WHERE p.event_id = e.id))),

    -- Patrons
    (18, 'patrons', 'patrons with no loyalty tier (loaded as NONE)',
         (SELECT COUNT(*) FROM patron WHERE loyalty_tier IS NULL)),
    (19, 'patrons', 'patrons with no membership expiry (status NONE)',
         (SELECT COUNT(*) FROM patron WHERE membership_expiry IS NULL)),
    (20, 'patrons', 'patrons with empty preferences ({}), flag defaults to false',
         (SELECT COUNT(*) FROM patron WHERE preferences = '{}'::jsonb)),
    (21, 'patrons', 'patrons that never bought a ticket',
         (SELECT COUNT(*) FROM patron p
          WHERE NOT EXISTS (SELECT 1 FROM cart c JOIN cart_item ci ON ci.cart_id = c.id
                            JOIN "ORDER" o ON o.cart_id = c.id
                            WHERE c.patron_id = p.id)))
) AS t(n, category, issue, affected_rows)
ORDER BY n;
