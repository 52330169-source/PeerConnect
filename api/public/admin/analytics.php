<?php
declare(strict_types=1);

/*
 * GET: top-helper figures. Only finished sessions that had a student count
 * (the v_top_helpers view), so cancelled and future bookings are left out.
 */
require_once __DIR__ . '/../../src/auth.php';

start_endpoint('GET');
require_panel('admin');

$helpers = db()->query(
    'SELECT tutor_name, sessions_held, students_helped, unique_students
     FROM v_top_helpers ORDER BY students_helped DESC, sessions_held DESC, tutor_name LIMIT 10'
)->fetchAll();

$subjects = db()->query(
    "SELECT subjects.name, COUNT(*) AS students_helped
     FROM reservations r
     JOIN availability_slots s ON s.id = r.slot_id
     JOIN subjects ON subjects.id = s.subject_id
     WHERE r.status = 'booked' AND s.status = 'open' AND s.end_at <= UTC_TIMESTAMP()
     GROUP BY subjects.id, subjects.name
     ORDER BY students_helped DESC, subjects.name"
)->fetchAll();

send_json(200, [
    'status' => 'ok',
    'helpers' => array_map(fn($row) => [
        'name' => $row['tutor_name'],
        'sessions_held' => (int) $row['sessions_held'],
        'students_helped' => (int) $row['students_helped'],
        'unique_students' => (int) $row['unique_students'],
    ], $helpers),
    'subjects' => array_map(fn($row) => [
        'name' => $row['name'],
        'students_helped' => (int) $row['students_helped'],
    ], $subjects),
]);
