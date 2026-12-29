<?php
declare(strict_types=1);

// POST: checks the emailed code and only then creates the account.
require_once __DIR__ . '/../../src/registration.php';

start_endpoint('POST');
$data = read_json_body();
$email = normalise_email(input_string($data, 'email'));
$token = input_string($data, 'registration_token');
$code = input_string($data, 'code');

if (!preg_match('/^[0-9]{6}$/', $code)) {
    send_error(422, 'Enter the 6-digit code from the email.', 'invalid_input', ['field' => 'code']);
}

$db = db();
$db->beginTransaction();
// The row lock makes parallel guesses wait, so none escapes the attempt limit.
$pending = find_pending($email, true);

$failure = null;
if ($pending === null || !token_matches($pending, $token)) {
    $failure = [410, 'This registration is no longer active. Please register again.', 'registration_gone'];
} elseif ((int) $pending['expired'] === 1) {
    $failure = [410, 'The code has expired. Ask for a new one.', 'code_expired'];
} elseif ((int) $pending['attempts'] >= CODE_MAX_ATTEMPTS) {
    $failure = [429, 'Too many wrong codes. Ask for a new one.', 'too_many_attempts'];
} elseif (!password_verify($code, unpack_code_hash($pending['code_hash'])[1])) {
    $db->prepare('UPDATE email_verifications SET attempts = attempts + 1 WHERE id = ?')
        ->execute([$pending['id']]);
    $left = CODE_MAX_ATTEMPTS - (int) $pending['attempts'] - 1;
    $failure = $left > 0
        ? [422, "Wrong code. Attempts left: $left.", 'wrong_code']
        : [429, 'Too many wrong codes. Ask for a new one.', 'too_many_attempts'];
}

if ($failure !== null) {
    $db->commit(); // keep the attempt count
    send_error($failure[0], $failure[1], $failure[2]);
}

try {
    $db->prepare(
        'INSERT INTO users (full_name, email, password_hash, email_verified_at)
         VALUES (?, ?, ?, UTC_TIMESTAMP())'
    )->execute([$pending['full_name'], $pending['email'], $pending['password_hash']]);
} catch (PDOException $e) {
    if ($e->getCode() !== '23000') {
        throw $e;
    }
    // The unique key on users.email is the final guard against duplicates.
    $db->rollBack();
    send_error(409, 'An account with this email already exists.', 'email_taken');
}
$db->prepare('DELETE FROM email_verifications WHERE id = ?')->execute([$pending['id']]);
$db->commit();

send_json(201, ['status' => 'ok', 'message' => 'Your account has been created.']);
