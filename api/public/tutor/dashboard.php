<?php
declare(strict_types=1);

// GET: summary numbers for the peer tutor panel.
require_once __DIR__ . '/../../src/auth.php';

start_endpoint('GET');
$user = require_panel('tutor');
$query = db()->prepare(
    "SELECT COUNT(*) AS sessions, COALESCE(SUM(reserved_count), 0) AS students
     FROM availability_slots
     WHERE tutor_id = ? AND status = 'open' AND end_at > UTC_TIMESTAMP()"
);
$query->execute([$user['id']]);
$row = $query->fetch();
send_json(200, ['status' => 'ok', 'summary' => [
    ['label' => 'Upcoming sessions', 'value' => (int) $row['sessions']],
    ['label' => 'Students booked', 'value' => (int) $row['students']],
]]);
