USE bookmyshow_ticketing;

INSERT INTO users (user_id, email, full_name) VALUES
  (1, 'asha@example.com', 'Asha Mehta'),
  (2, 'rohan@example.com', 'Rohan Iyer');

INSERT INTO theatres (theatre_id, name, address_line, city, timezone) VALUES
  (1, 'PVR Orion', 'Brigade Gateway, Dr Rajkumar Road', 'Bengaluru', 'Asia/Kolkata');

INSERT INTO screens (screen_id, theatre_id, screen_name) VALUES
  (1, 1, 'Audi 1'),
  (2, 1, 'IMAX');

INSERT INTO seat_categories (category_id, category_name, description) VALUES
  (1, 'Classic', 'Standard seats'),
  (2, 'Recliner', 'Premium recliner seats');

INSERT INTO seats (seat_id, screen_id, category_id, row_label, seat_number) VALUES
  (1, 1, 1, 'A', 1), (2, 1, 1, 'A', 2), (3, 1, 2, 'B', 1),
  (4, 2, 1, 'A', 1), (5, 2, 1, 'A', 2);

INSERT INTO movies (movie_id, title, runtime_minutes, certificate) VALUES
  (1, 'The Last Monsoon', 142, 'UA'),
  (2, 'Orbit: Beyond', 128, 'UA');

-- UTC instants for local shows on 2026-12-01 in Asia/Kolkata (UTC+05:30).
INSERT INTO shows (show_id, screen_id, movie_id, starts_at_utc, ends_at_utc, language, format) VALUES
  (101, 1, 1, '2026-12-01 03:30:00', '2026-12-01 06:02:00', 'Hindi', '2D'),
  (102, 1, 2, '2026-12-01 07:00:00', '2026-12-01 09:18:00', 'English', '2D'),
  (103, 2, 2, '2026-12-01 11:30:00', '2026-12-01 13:48:00', 'English', 'IMAX');

INSERT INTO bookings (booking_id, user_id, show_id, booking_reference, status, currency, total_amount) VALUES
  (501, 1, 101, 'BMS00000000000000000000001', 'CONFIRMED', 'INR', 360.00);

INSERT INTO show_seats (show_seat_id, show_id, seat_id, price, status, hold_token, hold_expires_at_utc, booking_id) VALUES
  (1001, 101, 1, 150.00, 'BOOKED', NULL, NULL, 501),
  (1002, 101, 2, 150.00, 'AVAILABLE', NULL, NULL, NULL),
  (1003, 101, 3, 210.00, 'BOOKED', NULL, NULL, 501),
  (1004, 102, 1, 180.00, 'AVAILABLE', NULL, NULL, NULL),
  (1005, 102, 2, 180.00, 'AVAILABLE', NULL, NULL, NULL),
  (1006, 103, 4, 250.00, 'AVAILABLE', NULL, NULL, NULL);

INSERT INTO booking_seats (booking_id, show_seat_id, price_at_booking) VALUES
  (501, 1001, 150.00), (501, 1003, 210.00);

INSERT INTO payments (payment_id, booking_id, provider, provider_payment_id, status, amount, currency) VALUES
  (701, 501, 'ExamplePay', 'pay_demo_0001', 'SUCCEEDED', 360.00, 'INR');
