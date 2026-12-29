<?php
declare(strict_types=1);

// GET ?id=: one session's details, and whether this student can book it.
require_once __DIR__ . '/../../src/booking.php';

start_endpoint('GET');
$user = require_panel('student');
$userId = (int) $user['id'];

$query = db()->prepare(OFFER_SELECT . ' AND s.id = ?');
$query->execute([(int) ($_GET['id'] ?? 0)]);
$row = $query->fetch();
if (!$row) {
    send_error(404, 'This session is no longer available.', 'not_found');
}

$mine = db()->prepare("SELECT 1 FROM reservations WHERE slot_id = ? AND student_id = ? AND status = 'booked'");
$mine->execute([$row['id'], $userId]);

$state = match (true) {
    (bool) $mine->fetchColumn() => 'booked',
    (int) $row['tutor_id'] === $userId => 'own',
    (int) $row['started'] === 1 => 'started',
    seats_left($row) === 0 => 'full',
    is_busy(db(), $userId, $row['start_at'], $row['end_at']) => 'conflict',
    default => 'available',
};

$subjects = db()->prepare(
    'SELECT s.name FROM tutor_subjects t JOIN subjects s ON s.id = t.subject_id
     WHERE t.tutor_id = ? AND t.is_active = 1 ORDER BY s.name'
);
$subjects->execute([$row['tutor_id']]);

send_json(200, [
    'status' => 'ok',
    'state' => $state,
    'session' => offer_json($row),
    // No email address: students do not need it to book.
    'tutor' => [
        'name' => $row['tutor_name'],
        'bio' => (string) $row['tutor_bio'],
        'subjects' => $subjects->fetchAll(PDO::FETCH_COLUMN),
    ],
]);
