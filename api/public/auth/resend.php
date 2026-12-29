<?php
declare(strict_types=1);

// POST: emails a new code for a pending registration. The old code stops
// working only once the new one has been sent.
require_once __DIR__ . '/../../src/registration.php';

start_endpoint('POST');
$data = read_json_body();
$email = normalise_email(input_string($data, 'email'));
$token = input_string($data, 'registration_token');

$config = require_working_email();
rate_limit('send_code', client_ip(), 20, 3600);

$pending = find_pending($email);
if ($pending === null || !token_matches($pending, $token)) {
    send_error(410, 'This registration is no longer active. Please register again.', 'registration_gone');
}

$db = db();
// Claim this send: only one of two parallel requests can pass the wait time.
$claim = $db->prepare(
    'UPDATE email_verifications SET last_sent_at = UTC_TIMESTAMP()
     WHERE id = ? AND last_sent_at <= UTC_TIMESTAMP() - INTERVAL ' . RESEND_SECONDS . ' SECOND'
);
$claim->execute([$pending['id']]);
if ($claim->rowCount() !== 1) {
    $wait = max(1, RESEND_SECONDS - (int) $pending['since_sent']);
    send_error(429, "Please wait $wait seconds before asking for a new code.", 'resend_too_soon', ['resend_in' => $wait]);
}
rate_limit('send_code', $email, SENDS_PER_HOUR, 3600);

$code = new_code();
if (!send_verification_email($config, $email, $pending['full_name'], $code, CODE_MINUTES)) {
    $db->prepare('UPDATE email_verifications SET last_sent_at = ? WHERE id = ?')
        ->execute([$pending['last_sent_at'], $pending['id']]);
    send_error(502, 'We could not send the email. Please try again later.', 'email_failed');
}

$db->prepare(
    'UPDATE email_verifications
     SET code_hash = ?, attempts = 0, expires_at = UTC_TIMESTAMP() + INTERVAL ' . CODE_MINUTES . ' MINUTE
     WHERE id = ?'
)->execute([pack_code_hash($token, $code), $pending['id']]);

send_json(200, [
    'status' => 'ok',
    'expires_in' => CODE_MINUTES * 60,
    'resend_in' => RESEND_SECONDS,
]);
