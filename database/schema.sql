-- PeerConnect database schema
-- Target: MySQL 8.0.16+ or MariaDB 10.4+ (InnoDB). Older versions ignore CHECK rules.
-- Import into an EMPTY database that you selected on your hosting control panel.
-- All DATETIME values are stored in UTC.

SET NAMES utf8mb4;
SET time_zone = '+00:00';

-- ---------------------------------------------------------------------------
-- Accounts
-- ---------------------------------------------------------------------------

-- A row is created only AFTER the email address has been verified.
-- One account can be a student and also a peer tutor (is_tutor = 1).
CREATE TABLE users (
    id                INT UNSIGNED NOT NULL AUTO_INCREMENT,
    full_name         VARCHAR(100) NOT NULL,
    email             VARCHAR(190) NOT NULL,
    password_hash     VARCHAR(255) NOT NULL,          -- PHP password_hash()
    role              ENUM('user', 'admin') NOT NULL DEFAULT 'user',
    is_tutor          TINYINT(1) NOT NULL DEFAULT 0,
    tutor_bio         VARCHAR(500) NULL,
    email_verified_at DATETIME NOT NULL,
    created_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_users_email (email),
    KEY idx_users_tutor (is_tutor, full_name),
    CONSTRAINT chk_users_is_tutor CHECK (is_tutor IN (0, 1)),
    CONSTRAINT chk_users_admin_not_tutor CHECK (role = 'user' OR is_tutor = 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Registrations waiting for the emailed code.
CREATE TABLE email_verifications (
    id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
    email         VARCHAR(190) NOT NULL,
    full_name     VARCHAR(100) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    code_hash     VARCHAR(255) NOT NULL,
    attempts      TINYINT UNSIGNED NOT NULL DEFAULT 0,
    expires_at    DATETIME NOT NULL,
    last_sent_at  DATETIME NOT NULL,
    created_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_email_verifications_email (email),
    KEY idx_email_verifications_expires (expires_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Single-use CAPTCHA challenges. Only a hash of the answer is stored.
CREATE TABLE captcha_challenges (
    id          CHAR(32) NOT NULL,                    -- random hex id sent to the app
    answer_hash VARCHAR(255) NOT NULL,
    expires_at  DATETIME NOT NULL,
    used_at     DATETIME NULL,
    created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_captcha_expires (expires_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Login sessions. The app keeps the token; the database keeps only its SHA-256.
CREATE TABLE auth_tokens (
    id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id    INT UNSIGNED NOT NULL,
    token_hash CHAR(64) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at DATETIME NOT NULL,                     -- created_at + 24 hours
    PRIMARY KEY (id),
    UNIQUE KEY uq_auth_tokens_hash (token_hash),
    KEY idx_auth_tokens_user (user_id),
    KEY idx_auth_tokens_expires (expires_at),
    CONSTRAINT fk_auth_tokens_user FOREIGN KEY (user_id)
        REFERENCES users (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Used to slow down password guessing and email-code spam.
CREATE TABLE rate_limit_events (
    id         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    action     ENUM('login', 'register', 'send_code', 'captcha') NOT NULL,
    identifier VARCHAR(190) NOT NULL,                 -- email or IP address
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_rate_limit_lookup (action, identifier, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- Reference data
-- ---------------------------------------------------------------------------

CREATE TABLE subjects (
    id        INT UNSIGNED NOT NULL AUTO_INCREMENT,
    code      VARCHAR(20) NOT NULL,
    name      VARCHAR(100) NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (id),
    UNIQUE KEY uq_subjects_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Rows are switched off with is_active instead of deleted, so history survives.
CREATE TABLE tutor_subjects (
    tutor_id   INT UNSIGNED NOT NULL,
    subject_id INT UNSIGNED NOT NULL,
    is_active  TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (tutor_id, subject_id),
    KEY idx_tutor_subjects_subject (subject_id),
    CONSTRAINT fk_tutor_subjects_tutor FOREIGN KEY (tutor_id)
        REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT fk_tutor_subjects_subject FOREIGN KEY (subject_id)
        REFERENCES subjects (id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE rooms (
    id           INT UNSIGNED NOT NULL AUTO_INCREMENT,
    name         VARCHAR(60) NOT NULL,
    location     VARCHAR(120) NOT NULL,
    max_capacity SMALLINT UNSIGNED NOT NULL,          -- students, tutor not counted
    is_active    TINYINT(1) NOT NULL DEFAULT 1,
    PRIMARY KEY (id),
    UNIQUE KEY uq_rooms_name (name),
    CONSTRAINT chk_rooms_capacity CHECK (max_capacity >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- Scheduling
-- ---------------------------------------------------------------------------

-- One tutoring session offered by a tutor. capacity > 1 means a group session.
-- The API must also check that capacity <= rooms.max_capacity.
-- Times sit on a 15-minute grid so the *_time_claims tables can work.
CREATE TABLE availability_slots (
    id             INT UNSIGNED NOT NULL AUTO_INCREMENT,
    tutor_id       INT UNSIGNED NOT NULL,
    subject_id     INT UNSIGNED NOT NULL,
    room_id        INT UNSIGNED NOT NULL,
    start_at       DATETIME NOT NULL,
    end_at         DATETIME NOT NULL,
    capacity       SMALLINT UNSIGNED NOT NULL,
    reserved_count SMALLINT UNSIGNED NOT NULL DEFAULT 0,
    status         ENUM('open', 'cancelled') NOT NULL DEFAULT 'open',
    created_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_slots_tutor_time (tutor_id, start_at),
    KEY idx_slots_room_time (room_id, start_at),
    KEY idx_slots_search (subject_id, status, start_at),
    KEY idx_slots_time (start_at),
    KEY idx_slots_tutor_subject (tutor_id, subject_id),
    -- A tutor can only offer subjects they registered for.
    CONSTRAINT fk_slots_tutor_subject FOREIGN KEY (tutor_id, subject_id)
        REFERENCES tutor_subjects (tutor_id, subject_id) ON DELETE RESTRICT,
    CONSTRAINT fk_slots_room FOREIGN KEY (room_id)
        REFERENCES rooms (id) ON DELETE RESTRICT,
    CONSTRAINT chk_slots_order CHECK (end_at > start_at),
    CONSTRAINT chk_slots_duration CHECK (TIMESTAMPDIFF(MINUTE, start_at, end_at) BETWEEN 30 AND 180),
    CONSTRAINT chk_slots_grid CHECK (
        MINUTE(start_at) % 15 = 0 AND SECOND(start_at) = 0 AND
        MINUTE(end_at) % 15 = 0 AND SECOND(end_at) = 0
    ),
    CONSTRAINT chk_slots_capacity CHECK (capacity >= 1),
    -- Last line of defence against overbooking.
    CONSTRAINT chk_slots_not_overbooked CHECK (reserved_count <= capacity),
    -- A slot with bookings cannot be cancelled.
    CONSTRAINT chk_slots_cancel_empty CHECK (status = 'open' OR reserved_count = 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- One row per student per slot. Booking again after cancelling reuses the row.
-- "Upcoming" and "past" are worked out from the slot's end_at.
CREATE TABLE reservations (
    id           INT UNSIGNED NOT NULL AUTO_INCREMENT,
    slot_id      INT UNSIGNED NOT NULL,
    student_id   INT UNSIGNED NOT NULL,
    status       ENUM('booked', 'cancelled') NOT NULL DEFAULT 'booked',
    booked_at    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    cancelled_at DATETIME NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uq_reservations_slot_student (slot_id, student_id),
    KEY idx_reservations_student (student_id, status),
    KEY idx_reservations_slot_status (slot_id, status),
    CONSTRAINT fk_reservations_slot FOREIGN KEY (slot_id)
        REFERENCES availability_slots (id) ON DELETE RESTRICT,
    CONSTRAINT fk_reservations_student FOREIGN KEY (student_id)
        REFERENCES users (id) ON DELETE RESTRICT,
    CONSTRAINT chk_reservations_cancel CHECK (
        (status = 'booked' AND cancelled_at IS NULL) OR
        (status = 'cancelled' AND cancelled_at IS NOT NULL)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Overlap prevention.
-- A session occupies 15-minute blocks, e.g. 09:00-10:00 takes 09:00, 09:15,
-- 09:30 and 09:45. The primary key lets each block be taken only once, so the
-- database itself rejects overlaps, even when two requests arrive together.

-- A person's busy time, whether tutoring or attending. One key covers both
-- roles, so nobody can tutor and attend at the same time.
CREATE TABLE user_time_claims (
    user_id     INT UNSIGNED NOT NULL,
    block_start DATETIME NOT NULL,
    slot_id     INT UNSIGNED NOT NULL,
    purpose     ENUM('tutoring', 'attending') NOT NULL,
    PRIMARY KEY (user_id, block_start),
    KEY idx_user_claims_slot (slot_id, user_id),
    CONSTRAINT fk_user_claims_user FOREIGN KEY (user_id)
        REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_user_claims_slot FOREIGN KEY (slot_id)
        REFERENCES availability_slots (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- A room's busy time.
CREATE TABLE room_time_claims (
    room_id     INT UNSIGNED NOT NULL,
    block_start DATETIME NOT NULL,
    slot_id     INT UNSIGNED NOT NULL,
    PRIMARY KEY (room_id, block_start),
    KEY idx_room_claims_slot (slot_id),
    CONSTRAINT fk_room_claims_room FOREIGN KEY (room_id)
        REFERENCES rooms (id) ON DELETE CASCADE,
    CONSTRAINT fk_room_claims_slot FOREIGN KEY (slot_id)
        REFERENCES availability_slots (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- Reminders and analytics
-- ---------------------------------------------------------------------------

-- Stops the same reminder being sent twice.
CREATE TABLE reminder_log (
    user_id INT UNSIGNED NOT NULL,
    slot_id INT UNSIGNED NOT NULL,
    channel ENUM('email', 'push') NOT NULL,
    sent_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, slot_id, channel),
    KEY idx_reminder_log_slot (slot_id),
    CONSTRAINT fk_reminder_log_user FOREIGN KEY (user_id)
        REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT fk_reminder_log_slot FOREIGN KEY (slot_id)
        REFERENCES availability_slots (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Admin "top helpers" chart: finished sessions that had at least one student.
CREATE VIEW v_top_helpers AS
SELECT u.id                       AS tutor_id,
       u.full_name                AS tutor_name,
       COUNT(DISTINCT s.id)       AS sessions_held,
       COUNT(r.id)                AS students_helped,
       COUNT(DISTINCT r.student_id) AS unique_students
FROM users u
JOIN availability_slots s ON s.tutor_id = u.id
JOIN reservations r       ON r.slot_id = s.id AND r.status = 'booked'
WHERE s.status = 'open' AND s.end_at <= UTC_TIMESTAMP()
GROUP BY u.id, u.full_name;
