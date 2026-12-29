<?php
declare(strict_types=1);

/*
 * POST {slot_id}: books one seat. Everything happens in one transaction:
 * the seat, the reservation and the student's time are taken together.
 */
require_once __DIR__ . '/../../src/booking.php';

start_endpoint('POST');
$user = require_panel('student');
$userId = (int) $user['id'];
$slotId = input_int(read_json_body(), 'slot_id');

in_transaction(function (PDO $db) use ($userId, $slotId): void {
    // The row lock makes requests for the same session wait their turn.
    $query = $db->prepare(
        'SELECT s.*, rooms.max_capacity, s.start_at <= UTC_TIMESTAMP() AS started
         FROM availability_slots s JOIN rooms ON rooms.id = s.room_id
         WHERE s.id = ? FOR UPDATE'
    );
    $query->execute([$slotId]);
    $slot = $query->fetch();
    if (!$slot || $slot['status'] !== 'open') {
        throw new Refusal(404, 'This session is no longer available.', 'not_found');
    }
    if ((int) $slot['tutor_id'] === $userId) {
        throw new Refusal(409, 'You cannot book your own session.', 'own_session');
    }
    if ((int) $slot['started'] === 1) {
        throw new Refusal(409, 'This session has already started.', 'already_started');
    }

    $existing = $db->prepare('SELECT status FROM reservations WHERE slot_id = ? AND student_id = ?');
    $existing->execute([$slotId, $userId]);
    $status = $existing->fetchColumn();
    if ($status === 'booked') {
        throw new Refusal(409, 'You have already booked this session.', 'already_booked');
    }
    if (seats_left($slot) === 0) {
        throw new Refusal(409, 'This session is full.', 'full');
    }

    $take = $db->prepare(
        'UPDATE availability_slots SET reserved_count = reserved_count + 1
         WHERE id = ? AND reserved_count < capacity'
    );
    $take->execute([$slotId]);
    if ($take->rowCount() !== 1) {
        throw new Refusal(409, 'This session is full.', 'full');
    }

    if ($status === 'cancelled') {
        $db->prepare(
            "UPDATE reservations SET status = 'booked', cancelled_at = NULL, booked_at = UTC_TIMESTAMP()
             WHERE slot_id = ? AND student_id = ?"
        )->execute([$slotId, $userId]);
    } else {
        $db->prepare('INSERT INTO reservations (slot_id, student_id) VALUES (?, ?)')
            ->execute([$slotId, $userId]);
    }

    // The primary key (person, 15-minute block) refuses any overlap, whether
    // the other booking is as a student or as a tutor.
    $claim = $db->prepare(
        "INSERT INTO user_time_claims (user_id, block_start, slot_id, purpose) VALUES (?, ?, ?, 'attending')"
    );
    $utc = new DateTimeZone('UTC');
    $blocks = time_blocks(
        new DateTimeImmutable($slot['start_at'], $utc),
        new DateTimeImmutable($slot['end_at'], $utc)
    );
    foreach ($blocks as $block) {
        try {
            $claim->execute([$userId, $block, $slotId]);
        } catch (PDOException $e) {
            if (($e->errorInfo[1] ?? 0) === 1062) {
                throw new Refusal(409, 'You already have a session during that time.', 'time_conflict');
            }
            throw $e;
        }
    }
});

send_json(201, ['status' => 'ok']);
