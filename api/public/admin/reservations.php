<?php
declare(strict_types=1);

/*
 * GET: reservations, newest session first. Optional filters:
 *   view=all|active|history, subject_id, room_id, from/to (UTC, session start)
 *   and offset for the next page.
 */
require_once __DIR__ . '/../../src/scheduling.php';

start_endpoint('GET');
require_panel('admin');
const PAGE = 50;

$where = ['1 = 1'];
$values = [];
$view = $_GET['view'] ?? 'all';
$active = "(r.status = 'booked' AND s.end_at > UTC_TIMESTAMP())";
if ($view === 'active') {
    $where[] = $active;
} elseif ($view === 'history') {
    $where[] = "NOT $active";
} elseif ($view !== 'all') {
    send_error(422, 'Unknown view.', 'invalid_input');
}
foreach (['subject_id' => 's.subject_id', 'room_id' => 's.room_id'] as $key => $column) {
    if ((int) ($_GET[$key] ?? 0) > 0) {
        $where[] = "$column = ?";
        $values[] = (int) $_GET[$key];
    }
}
foreach (['from' => 's.start_at >= ?', 'to' => 's.start_at < ?'] as $key => $condition) {
    if (!isset($_GET[$key])) {
        continue;
    }
    $time = parse_utc($_GET[$key]);
    if ($time === null) {
        send_error(422, 'Choose a valid date.', 'invalid_input');
    }
    $where[] = $condition;
    $values[] = $time->format('Y-m-d H:i:s');
}

$offset = max(0, (int) ($_GET['offset'] ?? 0));
$query = db()->prepare(
    "SELECT r.status, s.start_at, s.end_at, s.end_at <= UTC_TIMESTAMP() AS past,
            student.full_name AS student_name, tutor.full_name AS tutor_name,
            subjects.name AS subject_name, rooms.name AS room_name
     FROM reservations r
     JOIN availability_slots s ON s.id = r.slot_id
     JOIN users student ON student.id = r.student_id
     JOIN users tutor ON tutor.id = s.tutor_id
     JOIN subjects ON subjects.id = s.subject_id
     JOIN rooms ON rooms.id = s.room_id
     WHERE " . implode(' AND ', $where) . '
     ORDER BY s.start_at DESC, r.id DESC
     LIMIT ' . (PAGE + 1) . " OFFSET $offset"
);
$query->execute($values);
$rows = $query->fetchAll();

$options = fn(string $sql): array => array_map(
    fn($row) => ['id' => (int) $row['id'], 'name' => $row['name']],
    db()->query($sql)->fetchAll()
);

send_json(200, [
    'status' => 'ok',
    'has_more' => count($rows) > PAGE,
    'subjects' => $options('SELECT id, name FROM subjects ORDER BY name'),
    'rooms' => $options('SELECT id, name FROM rooms ORDER BY name'),
    'reservations' => array_map(fn($row) => [
        'student' => $row['student_name'],
        'tutor' => $row['tutor_name'],
        'subject' => $row['subject_name'],
        'room' => $row['room_name'],
        'start_at' => to_utc_text($row['start_at']),
        'end_at' => to_utc_text($row['end_at']),
        'state' => $row['status'] === 'cancelled'
            ? 'cancelled'
            : ((int) $row['past'] === 1 ? 'completed' : 'upcoming'),
    ], array_slice($rows, 0, PAGE)),
]);
