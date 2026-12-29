<?php
declare(strict_types=1);

/*
 * GET: sessions this student could book right now. Optional filters:
 * subject_id, and from/to (UTC) for the date and time window.
 * Full sessions, the student's own and ones clashing with their time are left
 * out.
 */
require_once __DIR__ . '/../../src/booking.php';

start_endpoint('GET');
$user = require_panel('student');

$sql = OFFER_SELECT . "
    AND subjects.is_active = 1 AND rooms.is_active = 1 AND u.is_tutor = 1
    AND s.start_at > UTC_TIMESTAMP()
    AND s.reserved_count < LEAST(s.capacity, rooms.max_capacity)
    AND s.tutor_id <> ?
    AND NOT EXISTS (
        SELECT 1 FROM user_time_claims c
        WHERE c.user_id = ? AND c.block_start >= s.start_at AND c.block_start < s.end_at
    )";
$values = [$user['id'], $user['id']];

$subjectId = (int) ($_GET['subject_id'] ?? 0);
if ($subjectId > 0) {
    $sql .= ' AND s.subject_id = ?';
    $values[] = $subjectId;
}
foreach (['from' => ' AND s.start_at >= ?', 'to' => ' AND s.end_at <= ?'] as $key => $condition) {
    if (!isset($_GET[$key])) {
        continue;
    }
    $time = parse_utc($_GET[$key]);
    if ($time === null) {
        send_error(422, 'Choose a valid date and time window.', 'invalid_input');
    }
    $sql .= $condition;
    $values[] = $time->format('Y-m-d H:i:s');
}

$query = db()->prepare($sql . ' ORDER BY s.start_at, subjects.name LIMIT 100');
$query->execute($values);

$subjects = db()->query('SELECT id, code, name FROM subjects WHERE is_active = 1 ORDER BY name')->fetchAll();

send_json(200, [
    'status' => 'ok',
    'subjects' => array_map(fn($s) => ['id' => (int) $s['id'], 'code' => $s['code'], 'name' => $s['name']], $subjects),
    'sessions' => array_map('offer_json', $query->fetchAll()),
]);
