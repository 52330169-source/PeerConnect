<?php
declare(strict_types=1);

// GET: summary numbers for the student panel.
require_once __DIR__ . '/../../src/auth.php';

start_endpoint('GET');
$user = require_panel('student');
$query = db()->prepare(
    "SELECT COUNT(*) FROM reservations r JOIN availability_slots s ON s.id = r.slot_id
     WHERE r.student_id = ? AND r.status = 'booked' AND s.end_at > UTC_TIMESTAMP()"
);
$query->execute([$user['id']]);
send_json(200, ['status' => 'ok', 'summary' => [
    ['label' => 'Upcoming reservations', 'value' => (int) $query->fetchColumn()],
]]);
