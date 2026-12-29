<?php
declare(strict_types=1);

// POST {slot_id}: cancels the student's booking and frees the seat and time.
require_once __DIR__ . '/../../src/booking.php';

start_endpoint('POST');
$user = require_panel('student');
$userId = (int) $user['id'];
$slotId = input_int(read_json_body(), 'slot_id');

in_transaction(function (PDO $db) use ($userId, $slotId): void {
    // Lock the session first, the same order as booking.
    $query = $db->prepare(
        'SELECT start_at <= UTC_TIMESTAMP() FROM availability_slots WHERE id = ? FOR UPDATE'
    );
    $query->execute([$slotId]);
    $started = $query->fetchColumn();
    if ($started === false) {
        throw new Refusal(404, 'You have no booking for this session.', 'not_found');
    }

    $cancel = $db->prepare(
        "UPDATE reservations SET status = 'cancelled', cancelled_at = UTC_TIMESTAMP()
         WHERE slot_id = ? AND student_id = ? AND status = 'booked'"
    );
    $cancel->execute([$slotId, $userId]);
    // No row changed: not yours, or already cancelled. A double tap stops here
    // and cannot free two seats.
    if ($cancel->rowCount() !== 1) {
        throw new Refusal(404, 'You have no booking for this session.', 'not_found');
    }
    if ((int) $started === 1) {
        throw new Refusal(409, 'This session has already started.', 'already_started');
    }

    $db->prepare('UPDATE availability_slots SET reserved_count = reserved_count - 1 WHERE id = ?')
        ->execute([$slotId]);
    $db->prepare("DELETE FROM user_time_claims WHERE slot_id = ? AND user_id = ? AND purpose = 'attending'")
        ->execute([$slotId, $userId]);
});

send_json(200, ['status' => 'ok']);
