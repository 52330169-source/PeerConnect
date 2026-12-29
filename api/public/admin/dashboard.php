<?php
declare(strict_types=1);

// GET: summary numbers for the admin panel.
require_once __DIR__ . '/../../src/auth.php';

start_endpoint('GET');
require_panel('admin');
$count = fn(string $sql): int => (int) db()->query($sql)->fetchColumn();
send_json(200, ['status' => 'ok', 'summary' => [
    ['label' => 'Accounts', 'value' => $count('SELECT COUNT(*) FROM users')],
    ['label' => 'Peer tutors', 'value' => $count('SELECT COUNT(*) FROM users WHERE is_tutor = 1')],
    ['label' => 'Upcoming bookings', 'value' => $count(
        "SELECT COUNT(*) FROM reservations r JOIN availability_slots s ON s.id = r.slot_id
         WHERE r.status = 'booked' AND s.end_at > UTC_TIMESTAMP()"
    )],
    ['label' => 'Subjects', 'value' => $count('SELECT COUNT(*) FROM subjects WHERE is_active = 1')],
    ['label' => 'Rooms', 'value' => $count('SELECT COUNT(*) FROM rooms WHERE is_active = 1')],
]]);
