<?php
declare(strict_types=1);

// GET: this user's coming sessions, so the phone can schedule its own alerts.
require_once __DIR__ . '/../../src/scheduling.php';

start_endpoint('GET');
$user = require_auth();

$query = db()->prepare(
    "SELECT s.id, s.start_at, subjects.name AS subject, rooms.name AS room, x.role
     FROM (
         SELECT slot_id AS id, 'student' AS role FROM reservations
         WHERE student_id = ? AND status = 'booked'
         UNION ALL
         SELECT id, 'tutor' AS role FROM availability_slots
         WHERE tutor_id = ? AND reserved_count > 0
     ) x
     JOIN availability_slots s ON s.id = x.id
     JOIN subjects ON subjects.id = s.subject_id
     JOIN rooms ON rooms.id = s.room_id
     WHERE s.status = 'open' AND s.start_at > UTC_TIMESTAMP()
     ORDER BY s.start_at LIMIT 50"
);
$query->execute([$user['id'], $user['id']]);

send_json(200, ['status' => 'ok', 'sessions' => array_map(fn($row) => [
    'slot_id' => (int) $row['id'],
    'role' => $row['role'],
    'subject' => $row['subject'],
    'room' => $row['room'],
    'start_at' => to_utc_text($row['start_at']),
], $query->fetchAll())]);
