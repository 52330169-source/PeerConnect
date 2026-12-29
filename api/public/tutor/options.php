<?php
declare(strict_types=1);

/*
 * GET: what the session form offers: the tutor's subjects and the rooms.
 * With ?start=...&end=... each room also says whether it is free then;
 * &slot=ID ignores that slot's own booking while it is being edited.
 */
require_once __DIR__ . '/../../src/scheduling.php';

start_endpoint('GET');
$user = require_panel('tutor');

$subjects = db()->prepare(
    'SELECT s.id, s.code, s.name FROM tutor_subjects t JOIN subjects s ON s.id = t.subject_id
     WHERE t.tutor_id = ? AND t.is_active = 1 AND s.is_active = 1 ORDER BY s.name'
);
$subjects->execute([$user['id']]);

$start = parse_utc($_GET['start'] ?? null);
$end = parse_utc($_GET['end'] ?? null);
$taken = [];
if ($start !== null && $end !== null && $end > $start) {
    $query = db()->prepare(
        'SELECT DISTINCT room_id FROM room_time_claims
         WHERE block_start >= ? AND block_start < ? AND slot_id <> ?'
    );
    $query->execute([
        $start->format('Y-m-d H:i:s'),
        $end->format('Y-m-d H:i:s'),
        (int) ($_GET['slot'] ?? 0),
    ]);
    $taken = array_map('intval', $query->fetchAll(PDO::FETCH_COLUMN));
}

$rooms = db()->query('SELECT id, name, location, max_capacity FROM rooms WHERE is_active = 1 ORDER BY max_capacity, name')->fetchAll();

send_json(200, [
    'status' => 'ok',
    'subjects' => array_map(fn($s) => ['id' => (int) $s['id'], 'code' => $s['code'], 'name' => $s['name']], $subjects->fetchAll()),
    'rooms' => array_map(fn($r) => [
        'id' => (int) $r['id'],
        'name' => $r['name'],
        'location' => $r['location'],
        'capacity' => (int) $r['max_capacity'],
        'free' => !in_array((int) $r['id'], $taken, true),
    ], $rooms),
]);
