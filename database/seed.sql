-- PeerConnect seed data. Run once, on an empty database, after schema.sql.
--
-- Part 1 (subjects, rooms) is real reference data.
-- Part 2 is DEMONSTRATION data for testing and the class demo. Skip it if you
-- want a clean database.
--
-- There are NO default passwords and NO admin account here. Demo users have
-- the password_hash '!', which password_verify() never accepts, so nobody can
-- log in as them. To create an admin, register normally in the app, then see
-- docs/database.md.

SET NAMES utf8mb4;
SET time_zone = '+00:00';

START TRANSACTION;

-- Part 1: reference data ----------------------------------------------------

INSERT INTO subjects (id, code, name) VALUES
    (1, 'CS-PROG',  'Programming Fundamentals'),
    (2, 'CS-DSA',   'Data Structures and Algorithms'),
    (3, 'CS-DB',    'Database Systems'),
    (4, 'MATH-CAL', 'Calculus'),
    (5, 'MATH-DM',  'Discrete Mathematics'),
    (6, 'PHYS-GEN', 'General Physics'),
    (7, 'ENG-TW',   'Technical Writing');

INSERT INTO rooms (id, name, location, max_capacity) VALUES
    (1, 'Study Room A', 'Library, 1st floor', 4),
    (2, 'Study Room B', 'Library, 1st floor', 6),
    (3, 'Lab 204',      'Science Building',   12),
    (4, 'Seminar 3',    'Main Building',      20);

-- Part 2: demonstration data ------------------------------------------------

INSERT INTO users (id, full_name, email, password_hash, is_tutor, tutor_bio, email_verified_at) VALUES
    (1, 'Lina Haddad',  'lina.demo@example.com',  '!', 1, 'Enjoys explaining recursion with drawings.', UTC_TIMESTAMP()),
    (2, 'Omar Khalil',  'omar.demo@example.com',  '!', 1, 'Calculus and discrete math practice.',       UTC_TIMESTAMP()),
    (3, 'Maya Saade',   'maya.demo@example.com',  '!', 1, 'SQL design and normalisation help.',         UTC_TIMESTAMP()),
    (4, 'Karim Nasser', 'karim.demo@example.com', '!', 0, NULL, UTC_TIMESTAMP()),
    (5, 'Sara Itani',   'sara.demo@example.com',  '!', 0, NULL, UTC_TIMESTAMP()),
    (6, 'Jad Mansour',  'jad.demo@example.com',   '!', 0, NULL, UTC_TIMESTAMP());

INSERT INTO tutor_subjects (tutor_id, subject_id) VALUES
    (1, 1), (1, 2),
    (2, 4), (2, 5),
    (3, 3), (3, 1);

-- Dates are relative to the day you run this file (times are UTC).
-- Slots 1-4 are in the past (history and charts); 5-8 are upcoming.
INSERT INTO availability_slots (id, tutor_id, subject_id, room_id, start_at, end_at, capacity) VALUES
    (1, 1, 1, 1, TIMESTAMP(UTC_DATE() - INTERVAL 14 DAY, '08:00:00'), TIMESTAMP(UTC_DATE() - INTERVAL 14 DAY, '09:00:00'), 4),
    (2, 1, 2, 2, TIMESTAMP(UTC_DATE() - INTERVAL  9 DAY, '11:00:00'), TIMESTAMP(UTC_DATE() - INTERVAL  9 DAY, '12:30:00'), 5),
    (3, 2, 4, 3, TIMESTAMP(UTC_DATE() - INTERVAL  7 DAY, '09:00:00'), TIMESTAMP(UTC_DATE() - INTERVAL  7 DAY, '10:00:00'), 10),
    (4, 3, 3, 1, TIMESTAMP(UTC_DATE() - INTERVAL  3 DAY, '13:00:00'), TIMESTAMP(UTC_DATE() - INTERVAL  3 DAY, '14:00:00'), 3),
    (5, 1, 2, 1, TIMESTAMP(UTC_DATE() + INTERVAL  2 DAY, '08:00:00'), TIMESTAMP(UTC_DATE() + INTERVAL  2 DAY, '09:00:00'), 4),
    (6, 2, 5, 2, TIMESTAMP(UTC_DATE() + INTERVAL  2 DAY, '08:00:00'), TIMESTAMP(UTC_DATE() + INTERVAL  2 DAY, '09:30:00'), 6),
    (7, 3, 3, 3, TIMESTAMP(UTC_DATE() + INTERVAL  3 DAY, '12:00:00'), TIMESTAMP(UTC_DATE() + INTERVAL  3 DAY, '13:00:00'), 8),
    (8, 2, 4, 1, TIMESTAMP(UTC_DATE() + INTERVAL  5 DAY, '10:00:00'), TIMESTAMP(UTC_DATE() + INTERVAL  5 DAY, '11:00:00'), 1);

-- Tutor Maya (3) also attends Lina's slot 5: one account, both roles.
INSERT INTO reservations (slot_id, student_id) VALUES
    (1, 4), (1, 5), (1, 6),
    (2, 4), (2, 6),
    (3, 5), (3, 6),
    (4, 4),
    (5, 4), (5, 3),
    (6, 5),
    (7, 6);

-- Fill the derived data from the rows above, the same way the API will.
UPDATE availability_slots s
SET s.reserved_count = (
    SELECT COUNT(*) FROM reservations r
    WHERE r.slot_id = s.id AND r.status = 'booked'
);

-- n = 0..11 gives the 15-minute blocks of a session of up to 3 hours.
INSERT INTO room_time_claims (room_id, block_start, slot_id)
SELECT s.room_id, s.start_at + INTERVAL (b.n * 15) MINUTE, s.id
FROM availability_slots s
JOIN (SELECT 0 AS n UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3
      UNION ALL SELECT 4 UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7
      UNION ALL SELECT 8 UNION ALL SELECT 9 UNION ALL SELECT 10 UNION ALL SELECT 11) b
  ON b.n * 15 < TIMESTAMPDIFF(MINUTE, s.start_at, s.end_at)
WHERE s.status = 'open';

INSERT INTO user_time_claims (user_id, block_start, slot_id, purpose)
SELECT p.user_id, s.start_at + INTERVAL (b.n * 15) MINUTE, s.id, p.purpose
FROM (
    SELECT id AS slot_id, tutor_id AS user_id, 'tutoring' AS purpose
    FROM availability_slots WHERE status = 'open'
    UNION ALL
    SELECT slot_id, student_id, 'attending'
    FROM reservations WHERE status = 'booked'
) p
JOIN availability_slots s ON s.id = p.slot_id
JOIN (SELECT 0 AS n UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3
      UNION ALL SELECT 4 UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL SELECT 7
      UNION ALL SELECT 8 UNION ALL SELECT 9 UNION ALL SELECT 10 UNION ALL SELECT 11) b
  ON b.n * 15 < TIMESTAMPDIFF(MINUTE, s.start_at, s.end_at);

COMMIT;
