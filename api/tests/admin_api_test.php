<?php
declare(strict_types=1);

/*
 * Tests the admin endpoints against the LOCAL API.
 *
 *   D:\xampp\php\php.exe api\tests\admin_api_test.php
 *
 * It creates temporary data and removes it again. Back up the database first.
 */

if (PHP_SAPI !== 'cli') {
    exit;
}

require_once __DIR__ . '/fixtures.php';

$db = db();
$usersBefore = (int) scalar('SELECT COUNT(*) FROM users');
$math = (int) scalar('SELECT id FROM subjects WHERE is_active = 1 ORDER BY id LIMIT 1');

function enrol(int $slot, int $student, bool $cancelled = false): void
{
    db()->prepare('INSERT INTO reservations (slot_id, student_id, status, cancelled_at) VALUES (?, ?, ?, ?)')
        ->execute([$slot, $student, $cancelled ? 'cancelled' : 'booked', $cancelled ? gmdate('Y-m-d H:i:s') : null]);
    if (!$cancelled) {
        db()->prepare('UPDATE availability_slots SET reserved_count = reserved_count + 1 WHERE id = ?')->execute([$slot]);
    }
}

function listed(string $query): array
{
    [, $body] = call('GET', "admin/reservations.php?$query", null, as_user('boss'));
    return $body['reservations'];
}

try {
    make_user('boss', 'admin');
    make_user('tina', 'user', true);
    foreach (['amal', 'badr', 'cyn'] as $name) {
        make_user($name);
    }
    $u = $fixtures['users'];
    $room = make_room('a', 6);

    // More students than anyone in the demo data, so this tutor leads.
    $past1 = make_slot($u['tina'], $math, $room, soon(-60 * 24 * 5), 6);
    $past2 = make_slot($u['tina'], $math, $room, soon(-60 * 24 * 4), 6);
    $future = make_slot($u['tina'], $math, $room, soon(60 * 24 * 5), 6);
    enrol($future, $u['amal']);
    enrol($past1, $u['cyn'], true);

    echo "Access\n";
    foreach (['tutors', 'reservations', 'analytics', 'dashboard'] as $page) {
        check("$page needs a login", call('GET', "admin/$page.php")[0] === 401);
        check("$page refuses a student", call('GET', "admin/$page.php", null, as_user('amal'))[0] === 403);
        check("$page refuses a tutor", call('GET', "admin/$page.php", null, as_user('tina'))[0] === 403);
    }

    echo "Tutor directory\n";
    [$status, $body] = call('GET', 'admin/tutors.php', null, as_user('boss'));
    $tina = array_column($body['tutors'], null, 'name')['API Test tina'] ?? null;
    check('lists tutors', $status === 200 && $tina !== null);
    check('every tutor account is listed', count($body['tutors']) === (int) scalar('SELECT COUNT(*) FROM users WHERE is_tutor = 1'));
    check('shows subjects and only upcoming sessions', count($tina['subjects']) === 1 && count($tina['sessions']) === 1 && $tina['sessions'][0]['booked'] === 1);
    check('no password fields anywhere', !str_contains(json_encode($body), 'password'));

    echo "Reservation history\n";
    enrol($past1, $u['amal']);
    enrol($past1, $u['badr']);
    enrol($past2, $u['amal']);
    enrol($past2, $u['cyn']);
    $mine = fn(array $rows) => array_values(array_filter($rows, fn($r) => $r['tutor'] === 'API Test tina'));
    $states = fn(string $query) => array_count_values(array_column($mine(listed($query)), 'state'));
    check('all reservations', $states("room_id=$room") == ['upcoming' => 1, 'completed' => 4, 'cancelled' => 1]);
    check('active only', $states("room_id=$room&view=active") == ['upcoming' => 1]);
    check('history only', $states("room_id=$room&view=history") == ['completed' => 4, 'cancelled' => 1]);
    check('filters by subject', count($mine(listed("room_id=$room&subject_id=$math"))) === 6 && listed("room_id=$room&subject_id=999999") === []);
    check('filters by date', $states('room_id=' . $room . '&from=' . utc(soon(0))) == ['upcoming' => 1]);
    check('filters by end date', count(listed('room_id=' . $room . '&to=' . utc(soon(0)))) === 5);
    check('bad input refused', call('GET', 'admin/reservations.php?view=x', null, as_user('boss'))[0] === 422 && call('GET', 'admin/reservations.php?from=soon', null, as_user('boss'))[0] === 422);
    [, $body] = call('GET', 'admin/reservations.php?offset=100000', null, as_user('boss'));
    check('paging past the end is empty', $body['reservations'] === [] && $body['has_more'] === false);

    echo "Top helpers\n";
    [$status, $body] = call('GET', 'admin/analytics.php', null, as_user('boss'));
    $top = array_column($body['helpers'], null, 'name')['API Test tina'] ?? null;
    check('counts finished sessions only, not cancelled or future', $status === 200 && $top === ['name' => 'API Test tina', 'sessions_held' => 2, 'students_helped' => 4, 'unique_students' => 3]);
    $order = array_column($body['helpers'], 'students_helped');
    $sorted = $order;
    rsort($sorted);
    check('most helpful first', $order === $sorted);
    $total = (int) scalar("SELECT COUNT(*) FROM reservations r JOIN availability_slots s ON s.id = r.slot_id WHERE r.status = 'booked' AND s.status = 'open' AND s.end_at <= UTC_TIMESTAMP()");
    check('subject figures add up to the database', array_sum(array_column($body['subjects'], 'students_helped')) === $total);
} finally {
    remove_fixtures();
}

finish($usersBefore);
