<?php
declare(strict_types=1);

// GET: the student's upcoming reservations and their history.
require_once __DIR__ . '/../../src/booking.php';

start_endpoint('GET');
$user = require_panel('student');

$query = db()->prepare(
    "SELECT s.id, s.start_at, s.end_at, subjects.name AS subject_name,
            u.full_name AS tutor_name, rooms.name AS room_name, r.status,
            s.end_at <= UTC_TIMESTAMP() AS past,
            s.start_at <= UTC_TIMESTAMP() AS started
     FROM reservations r
     JOIN availability_slots s ON s.id = r.slot_id
     JOIN subjects ON subjects.id = s.subject_id
     JOIN users u ON u.id = s.tutor_id
     JOIN rooms ON rooms.id = s.room_id
     WHERE r.student_id = ?
     ORDER BY s.start_at DESC LIMIT 200"
);
$query->execute([$user['id']]);

$upcoming = [];
$history = [];
foreach ($query->fetchAll() as $row) {
    $cancelled = $row['status'] === 'cancelled';
    $item = [
        'slot_id' => (int) $row['id'],
        'subject' => $row['subject_name'],
        'tutor' => $row['tutor_name'],
        'room' => $row['room_name'],
        'start_at' => to_utc_text($row['start_at']),
        'end_at' => to_utc_text($row['end_at']),
        'state' => $cancelled ? 'cancelled' : ((int) $row['past'] === 1 ? 'completed' : 'upcoming'),
        'can_cancel' => !$cancelled && (int) $row['started'] === 0,
    ];
    if ($item['state'] === 'upcoming') {
        array_unshift($upcoming, $item); // soonest first
    } else {
        $history[] = $item;
    }
}

send_json(200, ['status' => 'ok', 'upcoming' => $upcoming, 'history' => $history]);
