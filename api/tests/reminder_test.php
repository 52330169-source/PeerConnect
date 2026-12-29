<?php
declare(strict_types=1);

/*
 * Tests reminder selection, duplicate prevention and cancellation against the
 * LOCAL database. No email is sent: a recorder stands in for the mail server,
 * and only the sessions created here are processed.
 *
 *   D:\xampp\php\php.exe api\tests\reminder_test.php
 */

if (PHP_SAPI !== 'cli') {
    exit;
}

require_once __DIR__ . '/fixtures.php';
require_once __DIR__ . '/../src/config.php';
require_once __DIR__ . '/../src/mailer.php';
require_once __DIR__ . '/../src/reminders.php';

$db = db();
$usersBefore = (int) scalar('SELECT COUNT(*) FROM users');
$logBefore = (int) scalar('SELECT COUNT(*) FROM reminder_log');
$math = (int) scalar('SELECT id FROM subjects WHERE is_active = 1 ORDER BY id LIMIT 1');

$outbox = [];
$accept = true;
$record = function (string $email, string $name, string $subject, string $body) use (&$outbox, &$accept): bool {
    if ($accept) {
        $outbox[] = compact('email', 'subject', 'body');
    }
    return $accept;
};

try {
    make_user('tina', 'user', true);
    foreach (['amal', 'badr', 'demo'] as $name) {
        make_user($name);
    }
    $u = $fixtures['users'];
    $db->prepare("UPDATE users SET password_hash = '!' WHERE id = ?")->execute([$u['demo']]);
    $room = make_room('a', 6);

    $near = make_slot($u['tina'], $math, $room, soon(30), 6, 30);
    $far = make_slot($u['tina'], $math, $room, soon(180), 6);
    $empty = make_slot($u['tina'], $math, make_room('b', 6), soon(300), 6);
    $slots = [$near, $far, $empty];
    $run = function () use (&$outbox, $record, $slots): array {
        $outbox = [];
        return send_reminders(db(), $record, 'Asia/Beirut', $slots);
    };
    $to = function () use (&$outbox): array {
        return array_map(fn($m) => explode('-', explode('@', $m['email'])[0])[2], $outbox);
    };
    $book = fn(string $who, int $slot) => call('POST', 'student/reserve.php', ['slot_id' => $slot], as_user($who));

    echo "Who is reminded\n";
    check('nobody booked: nobody reminded', $run() === ['sent' => 0, 'failed' => 0]);
    check('booking works', $book('amal', $near)[0] === 201 && $book('badr', $far)[0] === 201 && $book('demo', $near)[0] === 201);

    echo "Failures and duplicates\n";
    $accept = false;
    check('a failed send is counted', $run() === ['sent' => 0, 'failed' => 2]);
    check('...and not logged, so it is retried', (int) scalar('SELECT COUNT(*) FROM reminder_log WHERE slot_id = ?', [$near]) === 0);
    $accept = true;
    $result = $run();
    $who = $to();
    sort($who);
    check('an allow-list limits who is due', array_column(due_reminders(db(), $slots, ["apitest-{$fixtures['run']}-nobody@example.test"]), 'email') === [] && mask_email('someone+student@gmail.com') === 'so***+student@gmail.com');
    $db->prepare('DELETE FROM reminder_log WHERE slot_id = ?')->execute([$near]);
    check('test and example addresses are skipped by the real sender', due_reminders(db(), $slots, [], true) === []
        && send_reminders(db(), $record, 'Asia/Beirut', $slots, [], true) === ['sent' => 0, 'failed' => 0]);
    $run();
    check('student and tutor of the near session only', $result === ['sent' => 2, 'failed' => 0] && $who === ['amal', 'tina']);
    check('message has subject, room and time zone', str_contains($outbox[0]['body'], 'Asia/Beirut') && str_contains($outbox[0]['body'], "apitest-{$fixtures['run']}-a") && str_starts_with($outbox[0]['subject'], 'Reminder: '));
    check('never sent twice', $run() === ['sent' => 0, 'failed' => 0]);

    echo "Cancellation\n";
    $db->prepare('DELETE FROM reminder_log WHERE slot_id = ?')->execute([$near]);
    call('POST', 'student/cancel.php', ['slot_id' => $near], as_user('amal'));
    call('POST', 'student/cancel.php', ['slot_id' => $near], as_user('demo'));
    check('a cancelled booking is not reminded, nor is the empty tutor', $run() === ['sent' => 0, 'failed' => 0]);

    echo "Phone alerts list\n";
    $mine = fn(string $who) => call('GET', 'reminders/upcoming.php', null, as_user($who))[1]['sessions'];
    check('needs a login', call('GET', 'reminders/upcoming.php')[0] === 401);
    check('student sees live bookings only', array_column($mine('badr'), 'slot_id') === [$far] && $mine('amal') === []);
    check('tutor sees booked sessions only', array_column($mine('tina'), 'slot_id') === [$far]);

    echo "Message building (nothing is sent)\n";
    $config = load_config();
    if (smtp_is_configured($config)) {
        $mail = smtp_client($config);
        $mail->setFrom(smtp_settings($config)['from_email']);
        $mail->addAddress('someone@example.test');
        [$mail->Subject, $mail->Body] = reminder_message([
            'role' => 'tutor', 'subject' => 'Databases', 'full_name' => 'T', 'tutor' => 'T',
            'room' => 'R', 'location' => 'L', 'reserved_count' => 2, 'start_at' => '2030-01-01 10:00:00',
        ], 'Asia/Beirut');
        check('the mail library accepts the message', $mail->preSend() && str_contains($mail->Body, '12:00'));
    }
    exec('"' . PHP_BINARY . '" "' . __DIR__ . '/../cron/send_reminders.php" --dry-run', $output, $code);
    check('the scheduled script runs (dry run)', $code === 0 && str_contains(implode('', $output), 'Nothing was sent'));
    check('the script is not reachable from the web', call('GET', '../cron/send_reminders.php')[0] === 404);
} finally {
    remove_fixtures();
}

check('reminder log is back to what it was', (int) scalar('SELECT COUNT(*) FROM reminder_log') === $logBefore);
finish($usersBefore);
