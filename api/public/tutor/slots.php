<?php
declare(strict_types=1);

// GET: this tutor's sessions, each with the names of the students booked.
require_once __DIR__ . '/../../src/scheduling.php';

start_endpoint('GET');
$user = require_panel('tutor');

$query = db()->prepare(
    "SELECT s.id, s.subject_id, s.room_id, s.start_at, s.end_at, s.capacity, s.reserved_count,
            subjects.name AS subject_name, rooms.name AS room_name,
            s.end_at <= UTC_TIMESTAMP() AS past,
            s.start_at <= UTC_TIMESTAMP() AS started
     FROM availability_slots s
     JOIN subjects ON subjects.id = s.subject_id
     JOIN rooms ON rooms.id = s.room_id
     WHERE s.tutor_id = ? AND s.status = 'open'
     ORDER BY past, IF(s.end_at <= UTC_TIMESTAMP(), NULL, s.start_at), s.start_at DESC
     LIMIT 100"
);
$query->execute([$user['id']]);
$slots = $query->fetchAll();

$students = db()->prepare(
    "SELECT u.full_name FROM reservations r JOIN users u ON u.id = r.student_id
     WHERE r.slot_id = ? AND r.status = 'booked' ORDER BY u.full_name"
);

send_json(200, [
    'status' => 'ok',
    'slots' => array_map(function (array $slot) use ($students): array {
        $students->execute([$slot['id']]);
        return [
            'id' => (int) $slot['id'],
            'subject_id' => (int) $slot['subject_id'],
            'subject' => $slot['subject_name'],
            'room_id' => (int) $slot['room_id'],
            'room' => $slot['room_name'],
            'start_at' => to_utc_text($slot['start_at']),
            'end_at' => to_utc_text($slot['end_at']),
            'capacity' => (int) $slot['capacity'],
            'booked' => (int) $slot['reserved_count'],
            'students' => $students->fetchAll(PDO::FETCH_COLUMN),
            'past' => (int) $slot['past'] === 1,
            'editable' => (int) $slot['started'] === 0 && (int) $slot['reserved_count'] === 0,
        ];
    }, $slots),
]);
