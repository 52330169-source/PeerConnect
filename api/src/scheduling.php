<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';

const BLOCK_MINUTES = 15;
const MIN_MINUTES = 30;
const MAX_MINUTES = 180;
const MAX_DAYS_AHEAD = 180;

// A refusal raised inside a transaction: it rolls back, then answers.
class Refusal extends RuntimeException
{
    public function __construct(
        public int $status,
        string $message,
        public string $reason,
        public ?string $field = null
    ) {
        parent::__construct($message);
    }
}

// Runs $work in ONE transaction: all of it is saved or none of it. A deadlock
// (two requests waiting for each other) is rare and safe to try once more.
function in_transaction(callable $work): mixed
{
    $db = db();
    for ($attempt = 1; ; $attempt++) {
        $db->beginTransaction();
        try {
            $result = $work($db);
            $db->commit();
            return $result;
        } catch (Refusal $refusal) {
            $db->rollBack();
            send_error(
                $refusal->status,
                $refusal->getMessage(),
                $refusal->reason,
                $refusal->field !== null ? ['field' => $refusal->field] : []
            );
        } catch (PDOException $e) {
            $db->rollBack();
            if (($e->errorInfo[1] ?? 0) !== 1213 || $attempt > 1) {
                throw $e;
            }
        }
    }
}

// The app sends and receives times in UTC, like "2027-03-05T09:15:00Z".
function parse_utc(mixed $text): ?DateTimeImmutable
{
    if (!is_string($text)) {
        return null;
    }
    $time = DateTimeImmutable::createFromFormat('!Y-m-d\TH:i:s\Z', $text, new DateTimeZone('UTC'));
    // The comparison rejects dates PHP would roll over, such as 30 February.
    return $time && $time->format('Y-m-d\TH:i:s\Z') === $text ? $time : null;
}

function to_utc_text(string $databaseTime): string
{
    return str_replace(' ', 'T', $databaseTime) . 'Z';
}

// The first problem with a session's time, or null if it is acceptable.
function time_problem(?DateTimeImmutable $start, ?DateTimeImmutable $end, ?DateTimeImmutable $now = null): ?string
{
    if ($start === null || $end === null) {
        return 'Choose a valid date, start time and end time.';
    }
    foreach ([$start, $end] as $time) {
        if ((int) $time->format('i') % BLOCK_MINUTES !== 0 || $time->format('s') !== '00') {
            return 'Times must be on a quarter hour (:00, :15, :30 or :45).';
        }
    }
    $minutes = intdiv($end->getTimestamp() - $start->getTimestamp(), 60);
    if ($minutes <= 0) {
        return 'The end time must be after the start time.';
    }
    if ($minutes < MIN_MINUTES || $minutes > MAX_MINUTES) {
        return 'A session must last from 30 minutes to 3 hours.';
    }
    $now ??= new DateTimeImmutable('now', new DateTimeZone('UTC'));
    if ($start <= $now) {
        return 'The start time is in the past.';
    }
    if ($start > $now->modify('+' . MAX_DAYS_AHEAD . ' days')) {
        return 'Choose a date within the next ' . MAX_DAYS_AHEAD . ' days.';
    }
    return null;
}

// The 15-minute blocks a session occupies, as database times.
function time_blocks(DateTimeImmutable $start, DateTimeImmutable $end): array
{
    $blocks = [];
    for ($time = $start; $time < $end; $time = $time->modify('+' . BLOCK_MINUTES . ' minutes')) {
        $blocks[] = $time->format('Y-m-d H:i:s');
    }
    return $blocks;
}

// Takes the room's and the tutor's time. Each block has a primary key, so the
// database itself refuses an overlap, even between simultaneous requests.
function claim_time(PDO $db, int $slotId, int $roomId, int $tutorId, array $blocks): void
{
    $claims = [
        [
            'INSERT INTO room_time_claims (room_id, block_start, slot_id) VALUES (?, ?, ?)',
            $roomId,
            'This room is already booked during that time.',
            'room_taken',
        ],
        [
            "INSERT INTO user_time_claims (user_id, block_start, slot_id, purpose) VALUES (?, ?, ?, 'tutoring')",
            $tutorId,
            'You are already tutoring or attending a session during that time.',
            'time_conflict',
        ],
    ];
    foreach ($claims as [$sql, $owner, $message, $reason]) {
        $insert = $db->prepare($sql);
        foreach ($blocks as $block) {
            try {
                $insert->execute([$owner, $block, $slotId]);
            } catch (PDOException $e) {
                if (($e->errorInfo[1] ?? 0) === 1062) {
                    throw new Refusal(409, $message, $reason);
                }
                throw $e;
            }
        }
    }
}

// Frees everything a slot holds. Only valid for a slot nobody has booked.
function release_time(PDO $db, int $slotId): void
{
    $db->prepare('DELETE FROM user_time_claims WHERE slot_id = ?')->execute([$slotId]);
    $db->prepare('DELETE FROM room_time_claims WHERE slot_id = ?')->execute([$slotId]);
}

// Locks a slot the tutor may still change: theirs, open, not started and with
// nobody booked.
function lock_own_free_slot(PDO $db, int $slotId, int $tutorId): array
{
    $query = $db->prepare(
        'SELECT *, start_at <= UTC_TIMESTAMP() AS started
         FROM availability_slots WHERE id = ? FOR UPDATE'
    );
    $query->execute([$slotId]);
    $slot = $query->fetch();
    // Someone else's slot looks the same as a missing one.
    if (!$slot || (int) $slot['tutor_id'] !== $tutorId || $slot['status'] !== 'open') {
        throw new Refusal(404, 'This session was not found.', 'not_found');
    }
    if ((int) $slot['started'] === 1) {
        throw new Refusal(409, 'This session has already started.', 'already_started');
    }
    if ((int) $slot['reserved_count'] > 0) {
        throw new Refusal(409, 'Students have booked this session, so it cannot be changed or removed.', 'has_bookings');
    }
    return $slot;
}

function input_int(array $data, string $key): int
{
    return is_int($data[$key] ?? null) ? $data[$key] : 0;
}
