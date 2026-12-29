<?php
declare(strict_types=1);

/*
 * Temporary accounts, rooms and sessions for the API tests. Everything made
 * here is removed again by remove_fixtures().
 */

require_once __DIR__ . '/../src/scheduling.php';
require_once __DIR__ . '/helpers.php';

$fixtures = ['users' => [], 'tokens' => [], 'rooms' => [], 'run' => bin2hex(random_bytes(4))];

// A usable password hash matters: reminders skip accounts that cannot log in.
function make_user(string $name, string $role = 'user', bool $tutor = false): int
{
    global $fixtures;
    db()->prepare(
        'INSERT INTO users (full_name, email, password_hash, role, is_tutor, email_verified_at)
         VALUES (?, ?, ?, ?, ?, UTC_TIMESTAMP())'
    )->execute([
        "API Test $name",
        "apitest-{$fixtures['run']}-$name@example.test",
        password_hash(bin2hex(random_bytes(12)), PASSWORD_DEFAULT),
        $role,
        $tutor ? 1 : 0,
    ]);
    $id = (int) db()->lastInsertId();
    $fixtures['users'][$name] = $id;
    $fixtures['tokens'][$name] = create_session($id);
    return $id;
}

function make_room(string $name, int $capacity): int
{
    global $fixtures;
    db()->prepare('INSERT INTO rooms (name, location, max_capacity) VALUES (?, ?, ?)')
        ->execute(["apitest-{$fixtures['run']}-$name", 'Test', $capacity]);
    return $fixtures['rooms'][$name] = (int) db()->lastInsertId();
}

function teach(int $tutorId, int $subjectId): void
{
    db()->prepare('INSERT IGNORE INTO tutor_subjects (tutor_id, subject_id) VALUES (?, ?)')
        ->execute([$tutorId, $subjectId]);
}

// $from is a UTC time; the session lasts $minutes. Claims its time like the
// real endpoint does, unless it is in the past.
function make_slot(int $tutorId, int $subjectId, int $roomId, DateTimeImmutable $from, int $seats = 2, int $minutes = 60): int
{
    teach($tutorId, $subjectId);
    $to = $from->modify("+$minutes minutes");
    db()->prepare(
        'INSERT INTO availability_slots (tutor_id, subject_id, room_id, start_at, end_at, capacity)
         VALUES (?, ?, ?, ?, ?, ?)'
    )->execute([$tutorId, $subjectId, $roomId, $from->format('Y-m-d H:i:s'), $to->format('Y-m-d H:i:s'), $seats]);
    $id = (int) db()->lastInsertId();
    claim_time(db(), $id, $roomId, $tutorId, time_blocks($from, $to));
    return $id;
}

// The next quarter hour at least $minutes from now.
function soon(int $minutes): DateTimeImmutable
{
    $time = time() + $minutes * 60;
    return (new DateTimeImmutable('@' . (intdiv($time + 899, 900) * 900)))->setTimezone(new DateTimeZone('UTC'));
}

function as_user(string $name): array
{
    global $fixtures;
    return ["Authorization: Bearer {$fixtures['tokens'][$name]}"];
}

function utc(DateTimeImmutable $time): string
{
    return $time->format('Y-m-d\TH:i:s\Z');
}

function scalar(string $sql, array $values = []): mixed
{
    $query = db()->prepare($sql);
    $query->execute($values);
    return $query->fetchColumn();
}

// Sends several requests at the same moment; returns their HTTP statuses.
function at_once(array $requests): array
{
    $multi = curl_multi_init();
    $handles = [];
    foreach ($requests as [$path, $who, $body]) {
        $handle = curl_init(BASE . $path);
        curl_setopt_array($handle, [
            CURLOPT_POST => true,
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_HTTPHEADER => [...as_user($who), 'Content-Type: application/json'],
            CURLOPT_POSTFIELDS => json_encode($body),
        ]);
        curl_multi_add_handle($multi, $handle);
        $handles[] = $handle;
    }
    do {
        curl_multi_exec($multi, $running);
        curl_multi_select($multi);
    } while ($running > 0);
    $codes = array_map(fn($h) => curl_getinfo($h, CURLINFO_HTTP_CODE), $handles);
    sort($codes);
    return $codes;
}

function remove_fixtures(): void
{
    global $fixtures;
    $db = db();
    if ($fixtures['users']) {
        $ids = implode(',', $fixtures['users']);
        $db->exec("DELETE r FROM reservations r JOIN availability_slots s ON s.id = r.slot_id WHERE s.tutor_id IN ($ids) OR r.student_id IN ($ids)");
        // Claims and reminder log rows go with their slot (ON DELETE CASCADE).
        $db->exec("DELETE FROM availability_slots WHERE tutor_id IN ($ids)");
        $db->exec("DELETE FROM tutor_subjects WHERE tutor_id IN ($ids)");
        $db->exec("DELETE FROM users WHERE id IN ($ids)");
    }
    if ($fixtures['rooms']) {
        $db->exec('DELETE FROM rooms WHERE id IN (' . implode(',', $fixtures['rooms']) . ')');
    }
}
