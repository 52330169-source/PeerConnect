<?php
declare(strict_types=1);

/*
 * Turns one registered account into the administrator. Command line only.
 *
 *   php api/tools/make_admin.php name+admin@example.com
 *
 * The account must have been created in the app first (verified email, own
 * password), and must not be a tutor or hold upcoming bookings.
 */

if (PHP_SAPI !== 'cli') {
    exit; // never reachable from the web
}

require_once __DIR__ . '/../src/database.php';

function stop(string $message): never
{
    fwrite(STDERR, "$message Nothing was changed.\n");
    exit(1);
}

$email = strtolower(trim($argv[1] ?? ''));
if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
    stop('Give one email address.');
}

$query = db()->prepare(
    "SELECT id, role, is_tutor, password_hash = '!' AS demo,
            (SELECT COUNT(*) FROM reservations r JOIN availability_slots s ON s.id = r.slot_id
             WHERE r.student_id = users.id AND r.status = 'booked' AND s.end_at > UTC_TIMESTAMP()) AS bookings
     FROM users WHERE email = ?"
);
$query->execute([$email]);
$user = $query->fetch();

if (!$user) {
    stop('No account has that address. Register it in the app first.');
}
if ($user['role'] === 'admin') {
    echo "That account is already an administrator.\n";
    exit;
}
if ((int) $user['demo'] === 1) {
    stop('Demo accounts cannot log in.');
}
if ((int) $user['is_tutor'] === 1) {
    stop('A tutor account cannot be an administrator; register a separate one.');
}
if ((int) $user['bookings'] > 0) {
    stop('This account has upcoming reservations; cancel them or use another.');
}

db()->prepare("UPDATE users SET role = 'admin' WHERE id = ?")->execute([$user['id']]);
// Log in again so the app picks up the new role.
db()->prepare('DELETE FROM auth_tokens WHERE user_id = ?')->execute([$user['id']]);
echo "Done. That account is now an administrator. Log in again in the app.\n";
