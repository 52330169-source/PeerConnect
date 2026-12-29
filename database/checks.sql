-- Consistency checks. Each query must return NO rows.
-- They only read data, so they are safe to run at any time.

-- 1. Seat counter differs from the real number of bookings.
SELECT s.id AS slot_id, s.reserved_count, COUNT(r.id) AS booked
FROM availability_slots s
LEFT JOIN reservations r ON r.slot_id = s.id AND r.status = 'booked'
GROUP BY s.id, s.reserved_count
HAVING s.reserved_count <> COUNT(r.id);

-- 2. Slot capacity larger than its room.
SELECT s.id AS slot_id, s.capacity, m.max_capacity
FROM availability_slots s
JOIN rooms m ON m.id = s.room_id
WHERE s.capacity > m.max_capacity;

-- 3. Open slot without the right number of room blocks.
SELECT s.id AS slot_id, COUNT(c.block_start) AS room_blocks
FROM availability_slots s
LEFT JOIN room_time_claims c ON c.slot_id = s.id
WHERE s.status = 'open'
GROUP BY s.id, s.start_at, s.end_at
HAVING COUNT(c.block_start) <> TIMESTAMPDIFF(MINUTE, s.start_at, s.end_at) / 15;

-- 4. Tutor or booked student without the right number of time blocks.
SELECT p.slot_id, p.user_id, COUNT(c.block_start) AS user_blocks
FROM (
    SELECT id AS slot_id, tutor_id AS user_id
    FROM availability_slots WHERE status = 'open'
    UNION ALL
    SELECT slot_id, student_id FROM reservations WHERE status = 'booked'
) p
JOIN availability_slots s ON s.id = p.slot_id
LEFT JOIN user_time_claims c ON c.slot_id = p.slot_id AND c.user_id = p.user_id
GROUP BY p.slot_id, p.user_id, s.start_at, s.end_at
HAVING COUNT(c.block_start) <> TIMESTAMPDIFF(MINUTE, s.start_at, s.end_at) / 15;

-- 5. Claims left behind by a cancelled slot or reservation.
SELECT c.slot_id, c.user_id, c.block_start
FROM user_time_claims c
JOIN availability_slots s ON s.id = c.slot_id
LEFT JOIN reservations r
       ON r.slot_id = c.slot_id AND r.student_id = c.user_id AND r.status = 'booked'
WHERE s.status <> 'open'
   OR (c.purpose = 'attending' AND r.id IS NULL)
   OR (c.purpose = 'tutoring' AND c.user_id <> s.tutor_id);

SELECT c.slot_id, c.block_start
FROM room_time_claims c
JOIN availability_slots s ON s.id = c.slot_id
WHERE s.status <> 'open' OR c.room_id <> s.room_id;
