<?php
declare(strict_types=1);

require_once __DIR__ . '/request.php';
require_once __DIR__ . '/mailer.php';

// Rules for emailed codes.
const CODE_MINUTES = 10;
const CODE_MAX_ATTEMPTS = 5;
const RESEND_SECONDS = 60;
const SENDS_PER_HOUR = 5;          // per email address
const PENDING_HOURS = 24;          // unfinished sign-ups are removed after this

/*
 * How a pending registration is protected (table email_verifications):
 *
 * The app that signed up receives a random "registration token". The column
 * code_hash stores "sha256(token)|password_hash(code)". Resending or verifying
 * needs that token, so someone else who registers the same address cannot get
 * you to activate an account that has THEIR password.
 */

function new_code(): string
{
    return str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
}

function pack_code_hash(string $token, string $code): string
{
    return hash('sha256', $token) . '|' . password_hash($code, PASSWORD_DEFAULT);
}

// Returns [token hash, code hash].
function unpack_code_hash(string $stored): array
{
    return array_pad(explode('|', $stored, 2), 2, '');
}

function token_matches(array $pending, string $token): bool
{
    [$tokenHash] = unpack_code_hash($pending['code_hash']);
    return $token !== '' && hash_equals($tokenHash, hash('sha256', $token));
}

function normalise_email(string $email): string
{
    return strtolower(trim($email));
}

// Returns a list of [field, message] for the first problem, or null.
function registration_problem(string $name, string $email, string $password): ?array
{
    $length = mb_strlen($name);
    if ($length < 3 || $length > 100 || preg_match('/[\x00-\x1F\x7F<>]/', $name)) {
        return ['full_name', 'Enter your full name (3 to 100 characters).'];
    }
    if (strlen($email) > 190 || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
        return ['email', 'Enter a valid email address.'];
    }
    // bcrypt ignores everything after 72 bytes, so longer is refused.
    if (strlen($password) < 8 || strlen($password) > 72) {
        return ['password', 'Use a password of 8 to 72 characters.'];
    }
    if (!preg_match('/[A-Za-z]/', $password) || !preg_match('/[0-9]/', $password)) {
        return ['password', 'Include at least one letter and one number.'];
    }
    return null;
}

function email_has_account(string $email): bool
{
    $query = db()->prepare('SELECT 1 FROM users WHERE email = ?');
    $query->execute([$email]);
    return (bool) $query->fetchColumn();
}

function find_pending(string $email, bool $lock = false): ?array
{
    $query = db()->prepare(
        'SELECT *,
                expires_at <= UTC_TIMESTAMP() AS expired,
                TIMESTAMPDIFF(SECOND, last_sent_at, UTC_TIMESTAMP()) AS since_sent
         FROM email_verifications WHERE email = ?' . ($lock ? ' FOR UPDATE' : '')
    );
    $query->execute([$email]);
    return $query->fetch() ?: null;
}

function require_working_email(): array
{
    $config = load_config();
    if (!smtp_is_configured($config)) {
        send_error(503, 'Email sending is not set up on the server yet.', 'email_not_configured');
    }
    return $config;
}
