-- Tries to break the scheduling rules. LOCAL TEST DATABASE WITH SEED DATA ONLY.
-- Run with:  mysql --force ... peerconnect < constraint_tests.sql
-- EVERY statement between START TRANSACTION and ROLLBACK must FAIL (8 errors).
-- Nothing is saved.

START TRANSACTION;

-- 1. Tutor double-booked: Lina (user 1) already tutors slot 5 at this time.
INSERT INTO user_time_claims (user_id, block_start, slot_id, purpose)
SELECT 1, start_at, 6, 'tutoring' FROM availability_slots WHERE id = 5;

-- 2. Both roles: Maya (user 3) attends slot 5, so cannot also tutor then.
INSERT INTO user_time_claims (user_id, block_start, slot_id, purpose)
SELECT 3, start_at, 6, 'tutoring' FROM availability_slots WHERE id = 5;

-- 3. Room double-booked: room 1 is taken by slot 5.
INSERT INTO room_time_claims (room_id, block_start, slot_id)
SELECT 1, start_at, 6 FROM availability_slots WHERE id = 5;

-- 4. More seats taken than the slot has.
UPDATE availability_slots SET reserved_count = capacity + 1 WHERE id = 5;

-- 5. Cancelling a slot that still has bookings.
UPDATE availability_slots SET status = 'cancelled' WHERE id = 5;

-- 6. Off the 15-minute grid.
UPDATE availability_slots SET start_at = start_at + INTERVAL 5 MINUTE WHERE id = 8;

-- 7. Longer than 3 hours.
UPDATE availability_slots SET end_at = start_at + INTERVAL 4 HOUR WHERE id = 8;

-- 8. Same student booked twice on one slot.
INSERT INTO reservations (slot_id, student_id) VALUES (5, 4);

ROLLBACK;
