<?php
declare(strict_types=1);

// POST: checks the details and emails a code. NO account is created here.
require_once __DIR__ . '/../../src/registration.php';
require_once __DIR__ . '/../../src/captcha.php';

start_endpoint('POST');
$data = read_json_body();

$name = input_string($data, 'full_name');
$email = normalise_email(input_string($data, 'email'));
// Passwords are not trimmed: spaces may be part of them.
$password = is_string($data['password'] ?? null) ? $data['password'] : '';

$problem = registration_problem($name, $email, $password);
if ($problem !== null) {
    send_error(422, $problem[1], 'invalid_input', ['field' => $problem[0]]);
}

$config = require_working_email();
rate_limit('register', client_ip(), 15, 3600);

if (!captcha_consume(input_string($data, 'captcha_id'), input_string($data, 'captcha_answer'))) {
    send_error(422, 'The security code was wrong or has expired. Try the new one.', 'captcha_failed', ['field' => 'captcha']);
}
if (email_has_account($email)) {
    send_error(409, 'An account with this email already exists.', 'email_taken', ['field' => 'email']);
}

$db = db();
$db->exec('DELETE FROM email_verifications WHERE created_at < UTC_TIMESTAMP() - INTERVAL ' . PENDING_HOURS . ' HOUR');

$pending = find_pending($email);
if ($pending !== null && (int) $pending['since_sent'] < RESEND_SECONDS) {
    send_error(429, 'A code was just sent to this address. Wait a minute and try again.', 'rate_limited');
}
rate_limit('send_code', $email, SENDS_PER_HOUR, 3600);

$token = bin2hex(random_bytes(16));
$code = new_code();
$passwordHash = password_hash($password, PASSWORD_DEFAULT);

// One pending row per email; signing up again replaces it.
$db->prepare(
    'INSERT INTO email_verifications
        (email, full_name, password_hash, code_hash, attempts, expires_at, last_sent_at, created_at)
     VALUES (?, ?, ?, ?, 0, UTC_TIMESTAMP() + INTERVAL ' . CODE_MINUTES . ' MINUTE, UTC_TIMESTAMP(), UTC_TIMESTAMP())
     ON DUPLICATE KEY UPDATE
        full_name = VALUES(full_name), password_hash = VALUES(password_hash),
        code_hash = VALUES(code_hash), attempts = 0, expires_at = VALUES(expires_at),
        last_sent_at = VALUES(last_sent_at), created_at = VALUES(created_at)'
)->execute([$email, $name, $passwordHash, pack_code_hash($token, $code)]);

if (!send_verification_email($config, $email, $name, $code, CODE_MINUTES)) {
    // Nothing was delivered, so do not leave a half-finished sign-up behind.
    $db->prepare('DELETE FROM email_verifications WHERE email = ?')->execute([$email]);
    send_error(502, 'We could not send the email. Please try again later.', 'email_failed');
}

send_json(200, [
    'status' => 'ok',
    'email' => $email,
    'registration_token' => $token,
    'expires_in' => CODE_MINUTES * 60,
    'resend_in' => RESEND_SECONDS,
]);
