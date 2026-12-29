<?php
declare(strict_types=1);

require_once __DIR__ . '/scheduling.php';

// What a student sees about a session: tutor, room and remaining seats.
const OFFER_SELECT = "
    SELECT s.id, s.tutor_id, s.subject_id, s.start_at, s.end_at, s.capacity, s.reserved_count,
           subjects.name AS subject_name,
           u.full_name AS tutor_name, u.tutor_bio,
           rooms.name AS room_name, rooms.location AS room_location, rooms.max_capacity,
           s.start_at <= UTC_TIMESTAMP() AS started
    FROM availability_slots s
    JOIN subjects ON subjects.id = s.subject_id
    JOIN users u ON u.id = s.tutor_id
    JOIN rooms ON rooms.id = s.room_id
    WHERE s.status = 'open'";

// Seats still free: never more than either the session or the room allows.
function seats_left(array $row): int
{
    return max(0, min((int) $row['capacity'], (int) $row['max_capacity']) - (int) $row['reserved_count']);
}

function offer_json(array $row): array
{
    return [
        'id' => (int) $row['id'],
        'subject_id' => (int) $row['subject_id'],
        'subject' => $row['subject_name'],
        'tutor' => $row['tutor_name'],
        'room' => $row['room_name'],
        'location' => $row['room_location'],
        'room_capacity' => (int) $row['max_capacity'],
        'capacity' => (int) $row['capacity'],
        'seats_left' => seats_left($row),
        'start_at' => to_utc_text($row['start_at']),
        'end_at' => to_utc_text($row['end_at']),
    ];
}

// True if the person is already tutoring or attending during these times.
function is_busy(PDO $db, int $userId, string $start, string $end): bool
{
    $query = $db->prepare(
        'SELECT 1 FROM user_time_claims
         WHERE user_id = ? AND block_start >= ? AND block_start < ? LIMIT 1'
    );
    $query->execute([$userId, $start, $end]);
    return (bool) $query->fetchColumn();
}
