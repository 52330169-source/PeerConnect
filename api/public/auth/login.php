<?php
declare(strict_types=1);

// POST: checks CAPTCHA and password, then starts a 24-hour session.
require_once __DIR__ . '/../../src/auth.php';
require_once __DIR__ . '/../../src/captcha.php';

const LOGIN_WINDOW = 900;          // 15 minutes
const LOGIN_TRIES_PER_ACCOUNT = 5; // same address from the same computer
const LOGIN_TRIES_PER_IP = 30;

start_endpoint('POST');
$data = read_json_body();
$email = strtolower(input_string($data, 'email'));
$password = is_string($data['password'] ?? null) ? $data['password'] : '';

if ($email === '' || strlen($email) > 190 || $password === '' || strlen($password) > 200) {
    send_error(422, 'Enter your email and password.', 'invalid_input');
}

rate_limit('login', client_ip(), LOGIN_TRIES_PER_IP, LOGIN_WINDOW);
if (!captcha_consume(input_string($data, 'captcha_id'), input_string($data, 'captcha_answer'))) {
    send_error(422, 'The security code was wrong or has expired. Try the new one.', 'captcha_failed');
}
$attemptKey = hash('sha256', $email . '|' . client_ip());
rate_limit('login', $attemptKey, LOGIN_TRIES_PER_ACCOUNT, LOGIN_WINDOW);

$query = db()->prepare('SELECT * FROM users WHERE email = ?');
$query->execute([$email]);
$user = $query->fetch();

// Verify against a dummy hash when there is no such user, so the reply takes
// about as long and does not reveal which addresses are registered.
$hash = $user ? $user['password_hash'] : password_hash(bin2hex(random_bytes(8)), PASSWORD_DEFAULT);
if (!password_verify($password, $hash) || !$user) {
    send_error(401, 'Wrong email or password.', 'invalid_credentials');
}

db()->prepare('DELETE FROM rate_limit_events WHERE action = ? AND identifier = ?')
    ->execute(['login', $attemptKey]);

send_json(200, [
    'status' => 'ok',
    'token' => create_session((int) $user['id']),
    'expires_in' => SESSION_SECONDS,
    'user' => public_user($user),
]);
