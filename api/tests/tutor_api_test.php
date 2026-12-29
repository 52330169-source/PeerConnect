<?php
declare(strict_types=1);

/*
 * Tests tutor registration and availability against the LOCAL API.
 *
 *   D:\xampp\php\php.exe api\tests\tutor_api_test.php
 *
 * It creates temporary accounts and two temporary rooms, and removes them and
 * everything they own afterwards. Back up the database first.
 */

if (PHP_SAPI !== 'cli') {
    exit;
}

require_once __DIR__ . '/../src/scheduling.php';
require_once __DIR__ . '/helpers.php';

$db = db();
$run = bin2hex(random_bytes(4));
$usersBefore = (int) $db->query('SELECT COUNT(*) FROM users')->fetchColumn();
$subjects = array_map('intval', $db->query('SELECT id FROM subjects WHERE is_active = 1 ORDER BY id LIMIT 3')->fetchAll(PDO::FETCH_COLUMN));
[$math, $db2, $other] = $subjects;

$users = [];
$tokens = [];
foreach (['ann' => 'user', 'bob' => 'user', 'cara' => 'user', 'boss' => 'admin'] as $name => $role) {
    $db->prepare('INSERT INTO users (full_name, email, password_hash, role, email_verified_at) VALUES (?, ?, ?, ?, UTC_TIMESTAMP())')
        ->execute(["API Test $name", "apitest-$run-$name@example.test", '!', $role]);
    $users[$name] = (int) $db->lastInsertId();
    $tokens[$name] = create_session($users[$name]);
}

$rooms = [];
foreach (['small' => 3, 'big' => 10] as $name => $capacity) {
    $db->prepare('INSERT INTO rooms (name, location, max_capacity) VALUES (?, ?, ?)')
        ->execute(["apitest-$run-$name", 'Test', $capacity]);
    $rooms[$name] = (int) $db->lastInsertId();
}

// A day far enough ahead not to meet the demo data.
$day = (new DateTimeImmutable('today', new DateTimeZone('UTC')))->modify('+90 days');
function at(string $clock, int $plusDays = 0): string
{
    global $day;
    [$h, $m] = array_map('intval', explode(':', $clock));
    return $day->modify("+$plusDays days")->setTime($h, $m)->format('Y-m-d\TH:i:s\Z');
}

function as_user(string $name): array
{
    global $tokens;
    return ["Authorization: Bearer {$tokens[$name]}"];
}

function save(string $who, int $room, string $from, string $to, int $seats = 2, array $extra = []): array
{
    global $math;
    return call('POST', 'tutor/slot_save.php', $extra + [
        'subject_id' => $math,
        'room_id' => $room,
        'start_at' => at($from),
        'end_at' => at($to),
        'capacity' => $seats,
    ], as_user($who));
}

function count_rows(string $sql, array $values): int
{
    $query = db()->prepare($sql);
    $query->execute($values);
    return (int) $query->fetchColumn();
}

function claims(int $slot): array
{
    return [
        count_rows('SELECT COUNT(*) FROM room_time_claims WHERE slot_id = ?', [$slot]),
        count_rows('SELECT COUNT(*) FROM user_time_claims WHERE slot_id = ?', [$slot]),
    ];
}

// Books a seat directly, as the next phase's reservation endpoint will.
function book(int $slot, int $student): void
{
    $db = db();
    $db->prepare('UPDATE availability_slots SET reserved_count = reserved_count + 1 WHERE id = ?')->execute([$slot]);
    $db->prepare('INSERT INTO reservations (slot_id, student_id) VALUES (?, ?)')->execute([$slot, $student]);
    $db->prepare(
        "INSERT INTO user_time_claims (user_id, block_start, slot_id, purpose)
         SELECT ?, block_start, slot_id, 'attending' FROM room_time_claims WHERE slot_id = ?"
    )->execute([$student, $slot]);
}

try {
    echo "Tutor registration\n";
    check('needs a login', call('GET', 'tutor/profile.php')[0] === 401);
    check('a student cannot use tutor pages yet', call('GET', 'tutor/slots.php', null, as_user('ann'))[0] === 403);
    check('an admin cannot become a tutor', call('POST', 'tutor/profile.php', ['subject_ids' => [$math]], as_user('boss'))[0] === 403);
    [$status, $body] = call('GET', 'tutor/profile.php', null, as_user('ann'));
    check('lists the real subjects, none selected', $status === 200 && $body['is_tutor'] === false && count($body['subjects']) >= 3 && !array_filter(array_column($body['subjects'], 'selected')));
    check('needs at least one subject', call('POST', 'tutor/profile.php', ['subject_ids' => []], as_user('ann'))[0] === 422);
    check('unknown subject refused', call('POST', 'tutor/profile.php', ['subject_ids' => [999999]], as_user('ann'))[0] === 422);
    check('registration succeeds', call('POST', 'tutor/profile.php', ['subject_ids' => [$math, $db2], 'bio' => 'Hello'], as_user('ann'))[0] === 200);
    check('account now has both panels', call('GET', 'auth/me.php', null, as_user('ann'))[1]['user']['panels'] === ['tutor', 'student']);
    call('POST', 'tutor/profile.php', ['subject_ids' => [$math]], as_user('bob'));

    echo "Creating sessions\n";
    [$status, $body] = save('ann', $rooms['small'], '09:00', '10:00', 3);
    $first = $body['id'] ?? 0;
    check('valid session created', $status === 201 && $first > 0);
    check('four blocks claimed for room and tutor', claims($first) === [4, 4]);
    check('tutor overlap refused (another room)', save('ann', $rooms['big'], '09:45', '10:45')[1]['code'] === 'time_conflict');
    check('room overlap refused (another tutor)', save('bob', $rooms['small'], '08:30', '09:15')[1]['code'] === 'room_taken');
    check('exactly the same time refused', save('bob', $rooms['small'], '09:00', '10:00')[0] === 409);
    check('nothing left behind by refusals', count_rows('SELECT COUNT(*) FROM availability_slots WHERE tutor_id IN (?, ?)', [$users['ann'], $users['bob']]) === 1);
    [$status, $body] = save('bob', $rooms['small'], '10:00', '10:30');
    $bobSlot = $body['id'] ?? 0;
    check('back-to-back in the same room is fine', $status === 201);

    check('more seats than the room refused', save('ann', $rooms['small'], '12:00', '13:00', 4)[1]['code'] === 'over_capacity');
    check('zero seats refused', save('ann', $rooms['small'], '12:00', '13:00', 0)[0] === 422);
    check('not on a quarter hour refused', save('ann', $rooms['big'], '12:05', '13:00')[0] === 422);
    check('shorter than 30 minutes refused', save('ann', $rooms['big'], '12:00', '12:15')[0] === 422);
    check('longer than 3 hours refused', save('ann', $rooms['big'], '12:00', '15:15')[0] === 422);
    check('end before start refused', save('ann', $rooms['big'], '13:00', '12:00')[0] === 422);
    check('past time refused', save('ann', $rooms['big'], '12:00', '13:00', 2, ['start_at' => '2020-01-01T09:00:00Z', 'end_at' => '2020-01-01T10:00:00Z'])[0] === 422);
    check('impossible date refused', save('ann', $rooms['big'], '12:00', '13:00', 2, ['start_at' => '2027-02-30T09:00:00Z'])[0] === 422);
    check('subject not taught refused', save('ann', $rooms['big'], '12:00', '13:00', 2, ['subject_id' => $other])[0] === 422);
    check('unknown room refused', save('ann', 999999, '12:00', '13:00')[0] === 422);
    check('student cannot create sessions', save('cara', $rooms['big'], '12:00', '13:00')[0] === 403);

    echo "Rooms and lists\n";
    [, $body] = call('GET', 'tutor/options.php?start=' . at('09:30') . '&end=' . at('10:00'), null, as_user('ann'));
    $free = array_column($body['rooms'], 'free', 'id');
    check('busy and free rooms reported with capacity', $free[$rooms['small']] === false && $free[$rooms['big']] === true && array_column($body['rooms'], 'capacity', 'id')[$rooms['small']] === 3);
    check('only own subjects offered', array_column($body['subjects'], 'id') !== [] && !in_array($other, array_column($body['subjects'], 'id'), true));
    [, $body] = call('GET', 'tutor/slots.php', null, as_user('ann'));
    check('tutor sees only their own sessions', array_column($body['slots'], 'id') === [$first]);

    echo "Editing\n";
    check('another tutor cannot edit it', save('bob', $rooms['big'], '14:00', '15:00', 2, ['id' => $first])[0] === 404);
    check('another tutor cannot remove it', call('POST', 'tutor/slot_remove.php', ['id' => $first], as_user('bob'))[0] === 404);
    check('a student cannot remove it', call('POST', 'tutor/slot_remove.php', ['id' => $first], as_user('cara'))[0] === 403);
    check('it can move over its own old time', save('ann', $rooms['small'], '09:15', '09:45', 2, ['id' => $first])[0] === 200 && claims($first) === [2, 2]);
    check('a clashing edit is refused', save('ann', $rooms['small'], '09:30', '10:30', 2, ['id' => $first])[1]['code'] === 'room_taken');
    check('...and keeps the old time', claims($first) === [2, 2] && count_rows("SELECT COUNT(*) FROM availability_slots WHERE id = ? AND TIME(start_at) = '09:15:00'", [$first]) === 1);

    echo "Tutoring against attending\n";
    book($bobSlot, $users['ann']); // Ann is a student in Bob's 10:00 session
    check('cannot tutor while attending', save('ann', $rooms['big'], '10:00', '11:00')[1]['code'] === 'time_conflict');

    echo "Booked sessions\n";
    book($first, $users['cara']);
    [, $body] = call('GET', 'tutor/slots.php', null, as_user('ann'));
    check('booked student is listed by name', $body['slots'][0]['students'] === ['API Test cara'] && $body['slots'][0]['booked'] === 1 && $body['slots'][0]['editable'] === false);
    check('booked session cannot be edited', save('ann', $rooms['big'], '16:00', '17:00', 2, ['id' => $first])[1]['code'] === 'has_bookings');
    check('booked session cannot be removed', call('POST', 'tutor/slot_remove.php', ['id' => $first], as_user('ann'))[1]['code'] === 'has_bookings');
    check('subject with a session cannot be dropped', call('POST', 'tutor/profile.php', ['subject_ids' => [$db2]], as_user('ann'))[1]['code'] === 'subject_in_use');

    echo "Removing\n";
    $free = save('ann', $rooms['big'], '18:00', '19:00')[1]['id'];
    check('empty session removed', call('POST', 'tutor/slot_remove.php', ['id' => $free], as_user('ann'))[0] === 200);
    check('its claims are released', claims($free) === [0, 0]);
    check('removing twice is refused', call('POST', 'tutor/slot_remove.php', ['id' => $free], as_user('ann'))[0] === 404);
    check('the time can be used again', save('ann', $rooms['big'], '18:00', '19:00')[0] === 201);

    echo "Simultaneous requests\n";
    $multi = curl_multi_init();
    $handles = [];
    foreach (['ann', 'bob'] as $who) {
        $handle = curl_init(BASE . 'tutor/slot_save.php');
        curl_setopt_array($handle, [
            CURLOPT_POST => true,
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_HTTPHEADER => [...as_user($who), 'Content-Type: application/json'],
            CURLOPT_POSTFIELDS => json_encode(['subject_id' => $math, 'room_id' => $rooms['big'], 'start_at' => at('09:00', 1), 'end_at' => at('10:00', 1), 'capacity' => 2]),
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
    check('two tutors, same room and time: exactly one wins', $codes === [201, 409]);
} finally {
    $ids = implode(',', $users);
    $db->exec("DELETE r FROM reservations r JOIN availability_slots s ON s.id = r.slot_id WHERE s.tutor_id IN ($ids)");
    // Claims go with their slot (ON DELETE CASCADE).
    $db->exec("DELETE FROM availability_slots WHERE tutor_id IN ($ids)");
    $db->exec("DELETE FROM tutor_subjects WHERE tutor_id IN ($ids)");
    $db->exec("DELETE FROM users WHERE id IN ($ids)");
    $db->exec('DELETE FROM rooms WHERE id IN (' . implode(',', $rooms) . ')');
}

finish($usersBefore);
