<?php
declare(strict_types=1);

require_once __DIR__ . '/database.php';

/*
 * One-hour email reminders. reminder_log has the key (user, session, channel),
 * so each person is reminded once, even if two runs happen together.
 */

const REMINDER_MINUTES = 60;

// Everyone who should be reminded now: students with a live booking, and
// tutors of sessions that have at least one student. Accounts that cannot log
// in (the seeded demo users) are never emailed.
// $realOnly also skips addresses in domains reserved for examples and tests,
// which can never receive mail.
function due_reminders(PDO $db, array $onlySlots = [], array $onlyEmails = [], bool $realOnly = false): array
{
    $due = "s.status = 'open' AND s.start_at > UTC_TIMESTAMP()
        AND s.start_at <= UTC_TIMESTAMP() + INTERVAL " . REMINDER_MINUTES . " MINUTE
        AND u.password_hash <> '!'
        AND NOT EXISTS (SELECT 1 FROM reminder_log l
                        WHERE l.user_id = u.id AND l.slot_id = s.id AND l.channel = 'email')";
    if ($realOnly) {
        $due .= " AND u.email NOT REGEXP '[@.](example[.](com|net|org)|test|invalid|example|localhost)$'";
    }
    if ($onlySlots) {
        $due .= ' AND s.id IN (' . implode(',', array_map('intval', $onlySlots)) . ')';
    }
    if ($onlyEmails) {
        $due .= ' AND u.email IN (' . implode(',', array_map([$db, 'quote'], $onlyEmails)) . ')';
    }
    $columns = 'u.id AS user_id, u.email, u.full_name, s.id AS slot_id, s.start_at,
        s.reserved_count, subjects.name AS subject, rooms.name AS room, rooms.location';
    $joins = 'JOIN subjects ON subjects.id = s.subject_id JOIN rooms ON rooms.id = s.room_id';

    return $db->query(
        "SELECT $columns, 'student' AS role, t.full_name AS tutor
         FROM reservations r
         JOIN availability_slots s ON s.id = r.slot_id
         JOIN users u ON u.id = r.student_id
         JOIN users t ON t.id = s.tutor_id
         $joins
         WHERE r.status = 'booked' AND $due
         UNION ALL
         SELECT $columns, 'tutor' AS role, u.full_name AS tutor
         FROM availability_slots s
         JOIN users u ON u.id = s.tutor_id
         $joins
         WHERE s.reserved_count > 0 AND $due"
    )->fetchAll();
}

// True if the reminder is still wanted at this very moment.
function still_due(PDO $db, array $reminder): bool
{
    $sql = $reminder['role'] === 'student'
        ? "SELECT 1 FROM reservations WHERE slot_id = ? AND student_id = ? AND status = 'booked'"
        : "SELECT 1 FROM availability_slots
           WHERE id = ? AND tutor_id = ? AND status = 'open' AND reserved_count > 0";
    $query = $db->prepare($sql);
    $query->execute([$reminder['slot_id'], $reminder['user_id']]);
    return (bool) $query->fetchColumn();
}

function reminder_message(array $r, string $timezone): array
{
    $start = (new DateTimeImmutable($r['start_at'], new DateTimeZone('UTC')))
        ->setTimezone(new DateTimeZone($timezone));
    $when = $start->format('l j F, H:i') . " ($timezone time)";
    $detail = $r['role'] === 'student'
        ? "Your tutor is {$r['tutor']}."
        : "Students booked: {$r['reserved_count']}.";
    return [
        "Reminder: {$r['subject']} at " . $start->format('H:i'),
        "Hello {$r['full_name']},\n\n"
            . "Your {$r['subject']} session starts within the hour.\n\n"
            . "When: $when\n"
            . "Where: {$r['room']}, {$r['location']}\n"
            . "$detail\n\n"
            . "PeerConnect\n",
    ];
}

// Shows enough to recognise your own test address without printing it.
function mask_email(string $email): string
{
    [$name, $domain] = explode('@', $email, 2) + [1 => ''];
    $tag = str_contains($name, '+') ? substr($name, strpos($name, '+')) : '';
    return substr($name, 0, 2) . '***' . $tag . '@' . $domain;
}

// $send($email, $name, $subject, $body) returns false if it was not accepted.
function send_reminders(
    PDO $db,
    callable $send,
    string $timezone,
    array $onlySlots = [],
    array $onlyEmails = [],
    bool $realOnly = false
): array
{
    $result = ['sent' => 0, 'failed' => 0];
    $claim = $db->prepare("INSERT IGNORE INTO reminder_log (user_id, slot_id, channel) VALUES (?, ?, 'email')");
    $release = $db->prepare("DELETE FROM reminder_log WHERE user_id = ? AND slot_id = ? AND channel = 'email'");

    foreach (due_reminders($db, $onlySlots, $onlyEmails, $realOnly) as $reminder) {
        $key = [$reminder['user_id'], $reminder['slot_id']];
        // Claim first: a second run finds the row and leaves it alone.
        $claim->execute($key);
        if ($claim->rowCount() !== 1) {
            continue;
        }
        if (!still_due($db, $reminder)) {
            $release->execute($key);
            continue;
        }
        [$subject, $body] = reminder_message($reminder, $timezone);
        if ($send($reminder['email'], $reminder['full_name'], $subject, $body)) {
            $result['sent']++;
        } else {
            $release->execute($key); // try again on the next run
            $result['failed']++;
        }
    }
    return $result;
}
