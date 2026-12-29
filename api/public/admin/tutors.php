<?php
declare(strict_types=1);

// GET: every peer tutor with their subjects and upcoming declared sessions.
require_once __DIR__ . '/../../src/scheduling.php';

start_endpoint('GET');
require_panel('admin');
$db = db();

$tutors = [];
foreach ($db->query('SELECT id, full_name, email, tutor_bio FROM users WHERE is_tutor = 1 ORDER BY full_name') as $row) {
    $tutors[(int) $row['id']] = [
        'name' => $row['full_name'],
        'email' => $row['email'],
        'bio' => (string) $row['tutor_bio'],
        'subjects' => [],
        'sessions' => [],
    ];
}

$subjects = $db->query(
    'SELECT t.tutor_id, s.name FROM tutor_subjects t JOIN subjects s ON s.id = t.subject_id
     WHERE t.is_active = 1 ORDER BY s.name'
);
foreach ($subjects as $row) {
    if (isset($tutors[(int) $row['tutor_id']])) {
        $tutors[(int) $row['tutor_id']]['subjects'][] = $row['name'];
    }
}

$slots = $db->query(
    "SELECT s.tutor_id, s.start_at, s.end_at, s.capacity, s.reserved_count,
            subjects.name AS subject_name, rooms.name AS room_name
     FROM availability_slots s
     JOIN subjects ON subjects.id = s.subject_id
     JOIN rooms ON rooms.id = s.room_id
     WHERE s.status = 'open' AND s.end_at > UTC_TIMESTAMP()
     ORDER BY s.start_at"
);
foreach ($slots as $row) {
    if (isset($tutors[(int) $row['tutor_id']])) {
        $tutors[(int) $row['tutor_id']]['sessions'][] = [
            'subject' => $row['subject_name'],
            'room' => $row['room_name'],
            'start_at' => to_utc_text($row['start_at']),
            'end_at' => to_utc_text($row['end_at']),
            'booked' => (int) $row['reserved_count'],
            'capacity' => (int) $row['capacity'],
        ];
    }
}

send_json(200, ['status' => 'ok', 'tutors' => array_values($tutors)]);
