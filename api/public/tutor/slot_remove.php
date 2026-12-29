<?php
declare(strict_types=1);

// POST: removes a session nobody has booked. The row is kept as "cancelled"
// so history stays intact; its time becomes free again.
require_once __DIR__ . '/../../src/scheduling.php';

start_endpoint('POST');
$user = require_panel('tutor');
$slotId = input_int(read_json_body(), 'id');

in_transaction(function (PDO $db) use ($slotId, $user): void {
    lock_own_free_slot($db, $slotId, (int) $user['id']);
    release_time($db, $slotId);
    $db->prepare("UPDATE availability_slots SET status = 'cancelled' WHERE id = ?")->execute([$slotId]);
});

send_json(200, ['status' => 'ok']);
