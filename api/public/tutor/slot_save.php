<?php
declare(strict_types=1);

// POST: creates a session, or changes one when "id" is given.
require_once __DIR__ . '/../../src/scheduling.php';

start_endpoint('POST');
$user = require_panel('tutor');
$tutorId = (int) $user['id'];
$data = read_json_body();

$slotId = input_int($data, 'id');
$subjectId = input_int($data, 'subject_id');
$roomId = input_int($data, 'room_id');
$capacity = input_int($data, 'capacity');
$start = parse_utc($data['start_at'] ?? null);
$end = parse_utc($data['end_at'] ?? null);

$problem = time_problem($start, $end);
if ($problem !== null) {
    send_error(422, $problem, 'invalid_time', ['field' => 'time']);
}
if ($capacity < 1) {
    send_error(422, 'Offer at least one seat.', 'invalid_input', ['field' => 'capacity']);
}

$id = in_transaction(function (PDO $db) use ($tutorId, $slotId, $subjectId, $roomId, $capacity, $start, $end): int {
    if ($slotId > 0) {
        lock_own_free_slot($db, $slotId, $tutorId);
    }

    // The tutor must teach this subject (row locked against removal).
    $teaches = $db->prepare(
        'SELECT 1 FROM tutor_subjects t JOIN subjects s ON s.id = t.subject_id
         WHERE t.tutor_id = ? AND t.subject_id = ? AND t.is_active = 1 AND s.is_active = 1 FOR UPDATE'
    );
    $teaches->execute([$tutorId, $subjectId]);
    if (!$teaches->fetchColumn()) {
        throw new Refusal(422, 'Choose one of the subjects you teach.', 'invalid_input', 'subject_id');
    }

    $room = $db->prepare('SELECT max_capacity FROM rooms WHERE id = ? AND is_active = 1 FOR UPDATE');
    $room->execute([$roomId]);
    $max = $room->fetchColumn();
    if ($max === false) {
        throw new Refusal(422, 'Choose an available room.', 'invalid_input', 'room_id');
    }
    if ($capacity > (int) $max) {
        throw new Refusal(422, "This room holds at most $max students.", 'over_capacity', 'capacity');
    }

    $values = [$subjectId, $roomId, $start->format('Y-m-d H:i:s'), $end->format('Y-m-d H:i:s'), $capacity];
    if ($slotId > 0) {
        // Let go of the old time first; a clash rolls this back too.
        release_time($db, $slotId);
        $db->prepare('DELETE FROM reminder_log WHERE slot_id = ?')->execute([$slotId]);
        $db->prepare(
            'UPDATE availability_slots
             SET subject_id = ?, room_id = ?, start_at = ?, end_at = ?, capacity = ? WHERE id = ?'
        )->execute([...$values, $slotId]);
        $id = $slotId;
    } else {
        $db->prepare(
            'INSERT INTO availability_slots (subject_id, room_id, start_at, end_at, capacity, tutor_id)
             VALUES (?, ?, ?, ?, ?, ?)'
        )->execute([...$values, $tutorId]);
        $id = (int) $db->lastInsertId();
    }
    claim_time($db, $id, $roomId, $tutorId, time_blocks($start, $end));
    return $id;
});

send_json($slotId > 0 ? 200 : 201, ['status' => 'ok', 'id' => $id]);
