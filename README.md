# BookMyShow ticketing database design

MySQL 8.0+ (InnoDB) schema for theatre showtimes, seat-level holds, bookings, payments, and replay-safe payment webhooks. The PDF submission is at [`output/pdf/bookmyshow-ticketing-database-design.pdf`](output/pdf/bookmyshow-ticketing-database-design.pdf).

## Run the SQL

Run these scripts in order in a MySQL 8.0+ client:

1. [`sql/01_schema.sql`](sql/01_schema.sql) creates the database and normalized tables.
2. [`sql/02_sample_data.sql`](sql/02_sample_data.sql) inserts example rows.
3. [`sql/03_showtimes_by_theatre_date.sql`](sql/03_showtimes_by_theatre_date.sql) is the P2 query. Change `@theatre_id` and `@local_show_date` before running.

Regenerate the PDF with `python scripts/build_submission.py` (requires ReportLab).

Named timezone support for `Asia/Kolkata` requires populated MySQL timezone tables. All stored show instants and hold expiries use UTC; the P2 query converts the theatre's local date boundaries to UTC, preserving index-friendly range filtering.

## Entities and normalization

| Entity | Purpose |
| --- | --- |
| `users` | Booking customer identity and unique email |
| `theatres` | Venue and IANA timezone |
| `screens` | Named auditorium within one theatre |
| `seat_categories` | Reusable seat class labels |
| `seats` | Physical seat position and category in a screen |
| `movies` | Movie catalog metadata |
| `shows` | Movie, screen, start/end instant, language, format |
| `show_seats` | Per-show seat inventory, lock state, hold token/expiry, current booking, price |
| `bookings` | Customer order and lifecycle |
| `booking_seats` | Seats and immutable price snapshot for a booking |
| `payments` | Provider payment records |
| `payment_webhook_events` | Durable deduplication key and processing status per provider event |

The design follows 1NF by storing one scalar value per column and one show-seat per `show_seats` row. It follows 2NF because non-key attributes depend on the full key; for example, `booking_seats.price_at_booking` depends on `(booking_id, show_seat_id)`. It follows 3NF/BCNF by keeping theatre data out of screens/shows, category names out of seats, movie metadata out of shows, and user/payment/webhook attributes in their own entities. Keys are candidate keys; non-key facts depend on a key, the whole key, and nothing but a key. Prices copied into `booking_seats` are intentional historical snapshots.

`UNIQUE(show_id, seat_id)` ensures one inventory record per physical seat per show; `UNIQUE(show_seat_id)` in `booking_seats` prevents one seat inventory record from being assigned to multiple bookings. The check constraint on `show_seats` ensures status, hold fields, and booking reference remain consistent.

## P2 query

The full executable query is in `sql/03_showtimes_by_theatre_date.sql`. It lists all shows at a theatre whose start time falls in the selected local calendar day, with movie, auditorium, language, format, and local start/end times. It uses a half-open UTC range (`>= day start`, `< next day start`), which handles midnight and daylight-saving transitions correctly and uses `ix_shows_screen_start` rather than applying a function to the indexed start column. Load MySQL timezone tables before using named zones.

## High-concurrency holds and payment processing

### Acquire seats

Use a short InnoDB transaction; sort requested seat IDs consistently to reduce deadlocks. For each requested show-seat, lock the row with `SELECT ... FOR UPDATE`, then accept only `AVAILABLE` or an expired `HELD` row. Change every requested row to `HELD` with the same cryptographically random 128-bit hold token and a UTC expiry (for example, now + 5 minutes). If any seat is unavailable, roll back the whole transaction. Commit before calling a payment provider. All writers must follow the same row-locking protocol.

Example statements for one seat (run on the same connection):

```sql
START TRANSACTION;
SELECT show_seat_id, status, hold_expires_at_utc, booking_id
FROM show_seats
WHERE show_id = 101 AND seat_id = 2
FOR UPDATE;

-- Application verifies AVAILABLE, or HELD with expiry <= UTC_TIMESTAMP(6).
UPDATE show_seats
SET status = 'HELD', hold_token = UNHEX('00112233445566778899AABBCCDDEEFF'),
    hold_expires_at_utc = UTC_TIMESTAMP(6) + INTERVAL 5 MINUTE, booking_id = NULL
WHERE show_id = 101 AND seat_id = 2
  AND (status = 'AVAILABLE'
       OR (status = 'HELD' AND hold_expires_at_utc <= UTC_TIMESTAMP(6)));
-- Require ROW_COUNT() = 1; otherwise ROLLBACK. COMMIT only after all seats succeed.
COMMIT;
```

For multiple seats, lock/update all requested rows in ascending `seat_id` order and commit only if the number of updated rows equals the request count. MySQL is authoritative: Redis can mirror `hold:{show_id}:{seat_id}` with the token and a TTL for fast availability checks/notifications, but a Redis miss/eviction never makes a SQL-held seat sellable. On confirmation, verify and condition on the hold token and unexpired SQL lease. This acts as a fencing check against stale clients and delayed expiry jobs.

### Release expired holds

An expiry worker may scan the indexed expiry key in small batches. The conditional update is safe if it races with confirmation: whichever transaction locks and changes the row first wins.

```sql
UPDATE show_seats
SET status = 'AVAILABLE', hold_token = NULL, hold_expires_at_utc = NULL
WHERE status = 'HELD' AND hold_expires_at_utc <= UTC_TIMESTAMP(6)
ORDER BY hold_expires_at_utc
LIMIT 500;
```

### Confirm and deduplicate webhooks

Insert `(provider, provider_event_id)` into `payment_webhook_events` under its unique key. In one database transaction, only the first delivery processes the event; duplicates return the already recorded result. Lock the booking and its show-seat rows, check the payment amount/currency and current hold token/expiry, then write the payment, booking status, and `BOOKED` seat states atomically. Set the event to `PROCESSED` in that same transaction. A unique provider payment ID provides a second idempotency guard. If an event arrives after the hold expires, do not take seats from another customer; mark the booking/payment for failure or refund handling. Never trust a webhook's claimed amount or booking state without checking persisted values and the provider signature.

### Concurrency and scale notes

- Pessimistic InnoDB row locks are suited to scarce seats and make competing buyers serialize on the exact inventory rows. Deadlocks remain possible; retry deadlock victims with bounded backoff and stable lock order.
- The unique constraints are final integrity guards; application checks alone cannot prevent double booking.
- `ix_shows_screen_start` supports theatre screens plus time range, `ix_show_seats_available` supports availability by show, and `ix_show_seats_expiry` supports expiry sweeps. Verify with `EXPLAIN ANALYZE` against realistic data.
- Keep transactions short: do not call Redis, queues, or payment APIs while holding database locks. Publish async notifications through an outbox/queue after commit in a production implementation.
- A production hold API should make retries idempotent (client request key), cap seats per booking, validate that selected seats belong to the show screen, and use database UTC time for all expiry decisions.

## Files

- `sql/01_schema.sql` - executable DDL.
- `sql/02_sample_data.sql` - representative example rows.
- `sql/03_showtimes_by_theatre_date.sql` - P2 query.
- `output/pdf/bookmyshow-ticketing-database-design.pdf` - formatted submission.
