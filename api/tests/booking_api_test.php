<?php
declare(strict_types=1);

/*
 * Tests searching, booking and cancelling against the LOCAL API.
 *
 *   D:\xampp\php\php.exe api\tests\booking_api_test.php
 *
 * It creates temporary data and removes it again. Back up the database first.
 */

if (PHP_SAPI !== 'cli') {
    exit;
}

require_once __DIR__ . '/fixtures.php';

$db = db();
$usersBefore = (int) scalar('SELECT COUNT(*) FROM users');
[$math, $data] = array_map('intval', $db->query('SELECT id FROM subjects WHERE is_active = 1 ORDER BY id LIMIT 2')->fetchAll(PDO::FETCH_COLUMN));

// A day far enough ahead not to meet the demo data.
$day = (new DateTimeImmutable('today', new DateTimeZone('UTC')))->modify('+100 days');
$at = fn(int $hour, int $minute = 0) => $day->setTime($hour, $minute);

function reserve(string $who, int $slot): array
{
    return call('POST', 'student/reserve.php', ['slot_id' => $slot], as_user($who));
}

function cancel(string $who, int $slot): array
{
    return call('POST', 'student/cancel.php', ['slot_id' => $slot], as_user($who));
}

// Ids of the test day's sessions offered to someone.
function found(string $who, string $query = ''): array
{
    global $at;
    [, $body] = call('GET', 'student/search.php?from=' . utc($at(0)) . '&to=' . utc($at(23)) . $query, null, as_user($who));
    return array_column($body['sessions'], 'id');
}

function consistent(int $slot): bool
{
    $counted = (int) scalar('SELECT reserved_count FROM availability_slots WHERE id = ?', [$slot]);
    $booked = (int) scalar("SELECT COUNT(*) FROM reservations WHERE slot_id = ? AND status = 'booked'", [$slot]);
    $claimers = (int) scalar("SELECT COUNT(DISTINCT user_id) FROM user_time_claims WHERE slot_id = ? AND purpose = 'attending'", [$slot]);
    return $counted === $booked && $booked === $claimers;
}

try {
    foreach (['tina', 'omar'] as $name) {
        make_user($name, 'user', true);
    }
    foreach (['amal', 'badr', 'cyn', 'dina', 'eli', 'fadi'] as $name) {
        make_user($name);
    }
    make_user('boss', 'admin');
    $u = $fixtures['users'];
    $roomA = make_room('a', 4);
    $roomB = make_room('b', 4);
    $roomC = make_room('c', 4);

    $morning = make_slot($u['tina'], $math, $roomA, $at(9), 2);
    $overlap = make_slot($u['omar'], $data, $roomB, $at(9, 30), 3);
    $later = make_slot($u['omar'], $data, $roomB, $at(11), 1);
    $omarMath = make_slot($u['omar'], $math, $roomC, $at(14), 2);

    echo "Search\n";
    check('needs a login', call('GET', 'student/search.php')[0] === 401);
    check('an admin cannot book', reserve('boss', $morning)[0] === 403);
    check('lists open sessions', array_values(array_intersect(found('amal'), [$morning, $overlap, $later, $omarMath])) === [$morning, $overlap, $later, $omarMath]);
    check('filters by subject', found('amal', "&subject_id=$math") === [$morning, $omarMath]);
    [, $body] = call('GET', 'student/search.php?from=' . utc($at(10, 45)) . '&to=' . utc($at(12)), null, as_user('amal'));
    check('filters by time window', array_column($body['sessions'], 'id') === [$later]);
    check('a bad window is refused', call('GET', 'student/search.php?from=yesterday', null, as_user('amal'))[0] === 422);
    check('tutors do not see their own', !in_array($morning, found('tina'), true));
    [, $body] = call('GET', "student/session.php?id=$morning", null, as_user('amal'));
    check('details show tutor, room and seats', $body['state'] === 'available' && $body['tutor']['name'] === 'API Test tina' && $body['session']['seats_left'] === 2 && $body['session']['room_capacity'] === 4 && !str_contains(json_encode($body), '@'));

    echo "Booking\n";
    check('booking succeeds', reserve('amal', $morning)[0] === 201);
    check('seat count goes down', call('GET', "student/session.php?id=$morning", null, as_user('badr'))[1]['session']['seats_left'] === 1);
    check('booking twice refused', reserve('amal', $morning)[1]['code'] === 'already_booked');
    check('overlapping session hidden from search', !in_array($overlap, found('amal'), true) && !in_array($morning, found('amal'), true));
    check('...and refused if requested', reserve('amal', $overlap)[1]['code'] === 'time_conflict');
    check('the refusal took no seat', (int) scalar('SELECT reserved_count FROM availability_slots WHERE id = ?', [$overlap]) === 0 && consistent($overlap));
    check('a later session is fine', reserve('amal', $later)[0] === 201);
    check('full session refused', reserve('badr', $later)[1]['code'] === 'full');
    check('full session hidden', !in_array($later, found('badr'), true));
    check('own session refused', reserve('tina', $morning)[1]['code'] === 'own_session');
    check('a tutor can book another tutor', reserve('tina', $omarMath)[0] === 201);
    check('...but not while teaching', reserve('tina', $overlap)[1]['code'] === 'time_conflict');
    check('unknown session refused', reserve('badr', 99999999)[0] === 404);

    echo "Cancelling\n";
    check('cannot cancel another student\'s booking', cancel('badr', $morning)[0] === 404);
    check('cancel succeeds', cancel('amal', $morning)[0] === 200);
    check('cancel twice refused', cancel('amal', $morning)[0] === 404);
    check('seat and time are released', consistent($morning) && (int) scalar('SELECT reserved_count FROM availability_slots WHERE id = ?', [$morning]) === 0 && in_array($overlap, found('amal'), true));
    check('can book again', reserve('amal', $morning)[0] === 201 && consistent($morning));
    cancel('amal', $morning);

    echo "Lists\n";
    $past = make_slot($u['tina'], $math, $roomA, soon(-60 * 24 * 3), 2);
    $db->prepare('UPDATE availability_slots SET reserved_count = 1 WHERE id = ?')->execute([$past]);
    $db->prepare('INSERT INTO reservations (slot_id, student_id) VALUES (?, ?)')->execute([$past, $u['amal']]);
    [, $body] = call('GET', 'student/reservations.php', null, as_user('amal'));
    check('upcoming holds only live bookings', array_column($body['upcoming'], 'slot_id') === [$later]);
    $history = array_column($body['history'], 'state', 'slot_id');
    check('history has completed and cancelled', ($history[$past] ?? '') === 'completed' && ($history[$morning] ?? '') === 'cancelled');
    check('a past session cannot be cancelled', cancel('amal', $past)[1]['code'] === 'already_started');
    check('...and stays booked', scalar('SELECT status FROM reservations WHERE slot_id = ?', [$past]) === 'booked');
    check('a past session cannot be booked', reserve('badr', $past)[1]['code'] === 'already_started');

    echo "Simultaneous requests\n";
    $last = make_slot($u['tina'], $math, $roomA, $at(16), 1);
    $codes = at_once(array_map(
        fn($who) => ['student/reserve.php', $who, ['slot_id' => $last]],
        ['badr', 'cyn', 'dina', 'eli', 'fadi']
    ));
    check('five students, one seat: exactly one wins', $codes === [201, 409, 409, 409, 409]);
    check('...and the counts agree', consistent($last));
    $x = make_slot($u['tina'], $math, $roomA, $at(18), 4);
    $y = make_slot($u['omar'], $data, $roomB, $at(18, 30), 4);
    $codes = at_once([
        ['student/reserve.php', 'cyn', ['slot_id' => $x]],
        ['student/reserve.php', 'cyn', ['slot_id' => $y]],
    ]);
    check('one student, two overlapping sessions: one wins', $codes === [201, 409] && consistent($x) && consistent($y));
    $z = make_slot($u['tina'], $math, $roomA, $at(20), 4);
    $codes = at_once(array_fill(0, 3, ['student/reserve.php', 'dina', ['slot_id' => $z]]));
    check('triple tap books once', $codes === [201, 409, 409] && consistent($z));
    $codes = at_once(array_fill(0, 3, ['student/cancel.php', 'dina', ['slot_id' => $z]]));
    check('triple tap cancel frees one seat', $codes === [200, 404, 404] && consistent($z));
} finally {
    remove_fixtures();
}

finish($usersBefore);
