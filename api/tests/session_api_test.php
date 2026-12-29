<?php
declare(strict_types=1);

/*
 * Tests login, sessions, logout and role access against the LOCAL API.
 *
 *   D:\xampp\php\php.exe api\tests\session_api_test.php
 *
 * It creates temporary accounts directly in the database, and CAPTCHA rows
 * whose answer it knows. Everything it creates is removed again.
 */

if (PHP_SAPI !== 'cli') {
    exit;
}

require_once __DIR__ . '/../src/auth.php';
require_once __DIR__ . '/../src/captcha.php';
require_once __DIR__ . '/helpers.php';

$db = db();
$run = bin2hex(random_bytes(4));
$password = 'Abcd-' . bin2hex(random_bytes(6)) . '1';
$captchaIds = [];
$lastEvent = (int) $db->query('SELECT COALESCE(MAX(id), 0) FROM rate_limit_events')->fetchColumn();
$usersBefore = (int) $db->query('SELECT COUNT(*) FROM users')->fetchColumn();
$emails = [];

foreach (['student' => ['user', 0], 'tutor' => ['user', 1], 'admin' => ['admin', 0]] as $kind => [$role, $tutor]) {
    $emails[$kind] = "apitest-$run-$kind@example.test";
    $db->prepare(
        'INSERT INTO users (full_name, email, password_hash, role, is_tutor, email_verified_at)
         VALUES (?, ?, ?, ?, ?, UTC_TIMESTAMP())'
    )->execute(["API Test $kind", $emails[$kind], password_hash($password, PASSWORD_DEFAULT), $role, $tutor]);
}

function captcha(string $answer = 'ABCD2', int $seconds = 300): string
{
    global $captchaIds;
    $id = bin2hex(random_bytes(16));
    $captchaIds[] = $id;
    db()->prepare('INSERT INTO captcha_challenges (id, answer_hash, expires_at) VALUES (?, ?, UTC_TIMESTAMP() + INTERVAL ? SECOND)')
        ->execute([$id, captcha_hash($id, $answer), $seconds]);
    return $id;
}

function login(string $email, string $pass, ?string $captchaId = null, string $answer = 'ABCD2'): array
{
    return call('POST', 'auth/login.php', [
        'email' => $email,
        'password' => $pass,
        'captcha_id' => $captchaId ?? captcha(),
        'captcha_answer' => $answer,
    ]);
}

function bearer(string $token): array
{
    return ["Authorization: Bearer $token"];
}

try {
    echo "Login\n";
    [$status, $body] = login($emails['student'], $password);
    $token = $body['token'] ?? '';
    check('valid login returns a token', $status === 200 && strlen($token) === 64);
    check('profile says student only', ($body['user']['panels'] ?? []) === ['student']);
    check('no password or hash in the reply', !str_contains(json_encode($body), 'password') && !str_contains(json_encode($body), '$2y$'));
    check('lifetime is 24 hours', $body['expires_in'] === 86400);

    $row = $db->prepare('SELECT TIMESTAMPDIFF(SECOND, created_at, expires_at) AS life, token_hash FROM auth_tokens WHERE token_hash = ?');
    $row->execute([hash('sha256', $token)]);
    $stored = $row->fetch();
    check('database keeps only the hash, expiring 24 h after creation', $stored && (int) $stored['life'] === 86400 && $stored['token_hash'] !== $token);

    [$wrongStatus, $wrong] = login($emails['student'], 'not-the-password1');
    [$unknownStatus, $unknown] = login("apitest-$run-nobody@example.test", 'not-the-password1');
    check('wrong password refused', $wrongStatus === 401 && $wrong['code'] === 'invalid_credentials');
    check('unknown email gets the same answer', $unknownStatus === 401 && $unknown === $wrong);

    [$status, $body] = login($emails['student'], $password, null, 'ZZZZZ');
    check('wrong CAPTCHA refused even with right password', $status === 422 && $body['code'] === 'captcha_failed');
    check('expired CAPTCHA refused', login($emails['student'], $password, captcha('ABCD2', -1))[0] === 422);
    $used = captcha();
    login($emails['student'], 'not-the-password1', $used);
    check('a CAPTCHA works only once', login($emails['student'], $password, $used)[0] === 422);
    check('login without CAPTCHA refused', login($emails['student'], $password, '')[0] === 422);

    for ($i = 0; $i < 6; $i++) {
        [$status, $body] = login($emails['admin'], 'not-the-password1');
    }
    check('sixth wrong password is rate limited', $status === 429 && $body['code'] === 'rate_limited');
    check('...also for the right password', login($emails['admin'], $password)[0] === 429);
    $db->prepare('DELETE FROM rate_limit_events WHERE id > ?')->execute([$lastEvent]);

    echo "Sessions\n";
    [$status, $body] = call('GET', 'auth/me.php', null, bearer($token));
    check('profile works with the token', $status === 200 && $body['user']['email'] === $emails['student']);
    check('remaining time counts down from 24 h', $body['expires_in'] > 86000 && $body['expires_in'] <= 86400);
    check('no token refused', call('GET', 'auth/me.php')[0] === 401);
    check('made-up token refused', call('GET', 'auth/me.php', null, bearer(str_repeat('a', 64)))[0] === 401);

    // Move this session 24 hours into the past instead of waiting a day.
    $age = function (string $token, int $seconds) use ($db): void {
        $db->prepare('UPDATE auth_tokens SET created_at = created_at - INTERVAL ? SECOND, expires_at = expires_at - INTERVAL ? SECOND WHERE token_hash = ?')
            ->execute([$seconds, $seconds, hash('sha256', $token)]);
    };
    $age($token, 86400 - 60);
    check('still valid one minute before 24 h', call('GET', 'auth/me.php', null, bearer($token))[0] === 200);
    check('using it does not extend it', call('GET', 'auth/me.php', null, bearer($token))[1]['expires_in'] <= 60);
    $age($token, 61);
    check('refused after 24 h', call('GET', 'auth/me.php', null, bearer($token))[0] === 401);
    check('expired token cannot open a panel', call('GET', 'student/dashboard.php', null, bearer($token))[0] === 401);

    echo "Roles\n";
    $tokens = [];
    foreach ($emails as $kind => $email) {
        $tokens[$kind] = login($email, $password)[1]['token'] ?? '';
    }
    $allowed = ['student' => ['student'], 'tutor' => ['tutor', 'student'], 'admin' => ['admin']];
    foreach ($allowed as $kind => $panels) {
        foreach (['student', 'tutor', 'admin'] as $panel) {
            $expected = in_array($panel, $panels, true) ? 200 : 403;
            $status = call('GET', "$panel/dashboard.php", null, bearer($tokens[$kind]))[0];
            check("$kind -> $panel panel: $expected", $status === $expected);
        }
    }
    check('panel without a session refused', call('GET', 'admin/dashboard.php')[0] === 401);
    check('claiming a role in the request changes nothing', call('GET', 'admin/dashboard.php?role=admin', null, bearer($tokens['student']))[0] === 403);

    echo "Registration cannot grant roles\n";
    $email = "apitest-$run-new@example.test";
    $emails['new'] = $email;
    $pendingToken = bin2hex(random_bytes(16));
    $db->prepare(
        'INSERT INTO email_verifications (email, full_name, password_hash, code_hash, expires_at, last_sent_at)
         VALUES (?, ?, ?, ?, UTC_TIMESTAMP() + INTERVAL 10 MINUTE, UTC_TIMESTAMP())'
    )->execute([$email, 'API Test new', password_hash($password, PASSWORD_DEFAULT), hash('sha256', $pendingToken) . '|' . password_hash('123456', PASSWORD_DEFAULT)]);
    call('POST', 'auth/verify.php', ['email' => $email, 'registration_token' => $pendingToken, 'code' => '123456', 'role' => 'admin', 'is_tutor' => 1]);
    [$status, $body] = login($email, $password);
    check('a new account can log in', $status === 200);
    check('and is only a student, despite asking for admin', ($body['user']['panels'] ?? []) === ['student']);

    echo "Logout\n";
    $first = $tokens['student'];
    $second = login($emails['student'], $password)[1]['token'];
    check('logout needs POST', call('GET', 'auth/logout.php', null, bearer($first))[0] === 405);
    check('logout succeeds', call('POST', 'auth/logout.php', '{}', bearer($first))[0] === 200);
    check('the old token is dead', call('GET', 'auth/me.php', null, bearer($first))[0] === 401);
    check('it cannot open panels', call('GET', 'student/dashboard.php', null, bearer($first))[0] === 401);
    check('logging out twice is refused', call('POST', 'auth/logout.php', '{}', bearer($first))[0] === 401);
    check('another device stays logged in', call('GET', 'auth/me.php', null, bearer($second))[0] === 200);

    echo "Transport\n";
    check('plain HTTP from another machine refused', !request_is_safe(['REMOTE_ADDR' => '203.0.113.5']));
    check('HTTPS accepted', request_is_safe(['REMOTE_ADDR' => '203.0.113.5', 'HTTPS' => 'on']));
    [$status, , $headers] = call('OPTIONS', 'auth/me.php', null, ['Origin: ' . (load_config()['allowed_origin'] ?? '')]);
    check('browser may send the Authorization header', $status === 204 && stripos($headers, 'Authorization') !== false);
} finally {
    foreach ($emails as $email) {
        $db->prepare('DELETE FROM email_verifications WHERE email = ?')->execute([$email]);
        // Sessions are deleted with their user (ON DELETE CASCADE).
        $db->prepare('DELETE FROM users WHERE email = ?')->execute([$email]);
    }
    foreach ($captchaIds as $id) {
        $db->prepare('DELETE FROM captcha_challenges WHERE id = ?')->execute([$id]);
    }
    $db->prepare('DELETE FROM rate_limit_events WHERE id > ?')->execute([$lastEvent]);
}

finish($usersBefore);
