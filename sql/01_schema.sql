-- BookMyShow-scale theatre showtimes and seat inventory (MySQL 8.0+, InnoDB).
-- Run in a dedicated database. All timestamps are stored in UTC; render in theatre timezone.
CREATE DATABASE IF NOT EXISTS bookmyshow_ticketing
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE bookmyshow_ticketing;

CREATE TABLE users (
  user_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  email VARCHAR(254) NOT NULL,
  full_name VARCHAR(160) NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (user_id),
  UNIQUE KEY uq_users_email (email)
) ENGINE=InnoDB;

CREATE TABLE theatres (
  theatre_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  name VARCHAR(160) NOT NULL,
  address_line VARCHAR(255) NOT NULL,
  city VARCHAR(100) NOT NULL,
  timezone VARCHAR(64) NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (theatre_id),
  KEY ix_theatres_city_name (city, name)
) ENGINE=InnoDB;

CREATE TABLE screens (
  screen_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  theatre_id BIGINT UNSIGNED NOT NULL,
  screen_name VARCHAR(80) NOT NULL,
  PRIMARY KEY (screen_id),
  UNIQUE KEY uq_screen_name_per_theatre (theatre_id, screen_name),
  CONSTRAINT fk_screens_theatre FOREIGN KEY (theatre_id)
    REFERENCES theatres (theatre_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE seat_categories (
  category_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  category_name VARCHAR(60) NOT NULL,
  description VARCHAR(255) NULL,
  PRIMARY KEY (category_id),
  UNIQUE KEY uq_seat_category_name (category_name)
) ENGINE=InnoDB;

CREATE TABLE seats (
  seat_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  screen_id BIGINT UNSIGNED NOT NULL,
  category_id BIGINT UNSIGNED NOT NULL,
  row_label VARCHAR(8) NOT NULL,
  seat_number SMALLINT UNSIGNED NOT NULL,
  PRIMARY KEY (seat_id),
  UNIQUE KEY uq_seat_position (screen_id, row_label, seat_number),
  KEY ix_seats_category (category_id),
  CONSTRAINT fk_seats_screen FOREIGN KEY (screen_id)
    REFERENCES screens (screen_id) ON DELETE RESTRICT,
  CONSTRAINT fk_seats_category FOREIGN KEY (category_id)
    REFERENCES seat_categories (category_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE movies (
  movie_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  title VARCHAR(200) NOT NULL,
  runtime_minutes SMALLINT UNSIGNED NOT NULL,
  certificate VARCHAR(12) NULL,
  PRIMARY KEY (movie_id),
  KEY ix_movies_title (title)
) ENGINE=InnoDB;

CREATE TABLE shows (
  show_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  screen_id BIGINT UNSIGNED NOT NULL,
  movie_id BIGINT UNSIGNED NOT NULL,
  starts_at_utc DATETIME(6) NOT NULL,
  ends_at_utc DATETIME(6) NOT NULL,
  language VARCHAR(40) NOT NULL,
  format VARCHAR(24) NOT NULL DEFAULT '2D',
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (show_id),
  KEY ix_shows_screen_start (screen_id, starts_at_utc, show_id),
  KEY ix_shows_movie (movie_id),
  CONSTRAINT fk_shows_screen FOREIGN KEY (screen_id)
    REFERENCES screens (screen_id) ON DELETE RESTRICT,
  CONSTRAINT fk_shows_movie FOREIGN KEY (movie_id)
    REFERENCES movies (movie_id) ON DELETE RESTRICT,
  CONSTRAINT chk_show_time CHECK (ends_at_utc > starts_at_utc)
) ENGINE=InnoDB;

CREATE TABLE bookings (
  booking_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id BIGINT UNSIGNED NOT NULL,
  show_id BIGINT UNSIGNED NOT NULL,
  booking_reference CHAR(26) NOT NULL,
  status ENUM('PENDING','CONFIRMED','EXPIRED','CANCELLED','PAYMENT_FAILED') NOT NULL,
  currency CHAR(3) NOT NULL DEFAULT 'INR',
  total_amount DECIMAL(12,2) NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (booking_id),
  UNIQUE KEY uq_booking_reference (booking_reference),
  KEY ix_booking_user_created (user_id, created_at),
  KEY ix_booking_show_status (show_id, status),
  CONSTRAINT fk_bookings_user FOREIGN KEY (user_id)
    REFERENCES users (user_id) ON DELETE RESTRICT,
  CONSTRAINT fk_bookings_show FOREIGN KEY (show_id)
    REFERENCES shows (show_id) ON DELETE RESTRICT,
  CONSTRAINT chk_booking_amount CHECK (total_amount >= 0)
) ENGINE=InnoDB;

CREATE TABLE show_seats (
  show_seat_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  show_id BIGINT UNSIGNED NOT NULL,
  seat_id BIGINT UNSIGNED NOT NULL,
  price DECIMAL(10,2) NOT NULL,
  status ENUM('AVAILABLE','HELD','BOOKED') NOT NULL DEFAULT 'AVAILABLE',
  hold_token BINARY(16) NULL,
  hold_expires_at_utc DATETIME(6) NULL,
  booking_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (show_seat_id),
  UNIQUE KEY uq_show_seat (show_id, seat_id),
  KEY ix_show_seats_available (show_id, status, seat_id),
  KEY ix_show_seats_expiry (status, hold_expires_at_utc),
  KEY ix_show_seats_booking (booking_id),
  CONSTRAINT fk_show_seats_show FOREIGN KEY (show_id)
    REFERENCES shows (show_id) ON DELETE RESTRICT,
  CONSTRAINT fk_show_seats_seat FOREIGN KEY (seat_id)
    REFERENCES seats (seat_id) ON DELETE RESTRICT,
  CONSTRAINT fk_show_seats_booking FOREIGN KEY (booking_id)
    REFERENCES bookings (booking_id) ON DELETE RESTRICT,
  CONSTRAINT chk_show_seat_price CHECK (price >= 0),
  CONSTRAINT chk_show_seat_state CHECK (
    (status = 'AVAILABLE' AND hold_token IS NULL AND hold_expires_at_utc IS NULL AND booking_id IS NULL)
    OR (status = 'HELD' AND hold_token IS NOT NULL AND hold_expires_at_utc IS NOT NULL AND booking_id IS NULL)
    OR (status = 'BOOKED' AND hold_token IS NULL AND hold_expires_at_utc IS NULL AND booking_id IS NOT NULL)
  )
) ENGINE=InnoDB;

CREATE TABLE booking_seats (
  booking_id BIGINT UNSIGNED NOT NULL,
  show_seat_id BIGINT UNSIGNED NOT NULL,
  price_at_booking DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (booking_id, show_seat_id),
  UNIQUE KEY uq_booking_seat_once (show_seat_id),
  CONSTRAINT fk_booking_seats_booking FOREIGN KEY (booking_id)
    REFERENCES bookings (booking_id) ON DELETE RESTRICT,
  CONSTRAINT fk_booking_seats_show_seat FOREIGN KEY (show_seat_id)
    REFERENCES show_seats (show_seat_id) ON DELETE RESTRICT,
  CONSTRAINT chk_booking_seat_price CHECK (price_at_booking >= 0)
) ENGINE=InnoDB;

CREATE TABLE payments (
  payment_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  booking_id BIGINT UNSIGNED NOT NULL,
  provider VARCHAR(40) NOT NULL,
  provider_payment_id VARCHAR(120) NOT NULL,
  status ENUM('PENDING','SUCCEEDED','FAILED','REFUNDED') NOT NULL,
  amount DECIMAL(12,2) NOT NULL,
  currency CHAR(3) NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (payment_id),
  UNIQUE KEY uq_provider_payment (provider, provider_payment_id),
  KEY ix_payments_booking (booking_id),
  CONSTRAINT fk_payments_booking FOREIGN KEY (booking_id)
    REFERENCES bookings (booking_id) ON DELETE RESTRICT,
  CONSTRAINT chk_payment_amount CHECK (amount >= 0)
) ENGINE=InnoDB;

CREATE TABLE payment_webhook_events (
  webhook_event_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  provider VARCHAR(40) NOT NULL,
  provider_event_id VARCHAR(160) NOT NULL,
  event_type VARCHAR(80) NOT NULL,
  payload JSON NOT NULL,
  processing_status ENUM('RECEIVED','PROCESSED','FAILED') NOT NULL DEFAULT 'RECEIVED',
  received_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  processed_at DATETIME(6) NULL,
  PRIMARY KEY (webhook_event_id),
  UNIQUE KEY uq_webhook_once (provider, provider_event_id),
  KEY ix_webhooks_pending (processing_status, received_at)
) ENGINE=InnoDB;
