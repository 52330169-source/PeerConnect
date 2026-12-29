<?php
declare(strict_types=1);

/*
 * Tests registration against the LOCAL API and database.
 *
 *   D:\xampp\php\php.exe api\tests\auth_api_test.php
 *
 * It sends no email. To test verification it writes its own pending
 * registration (with a code it knows) straight into the database, which only
 * someone with database access can do. Every row it creates is removed again.
 * This folder is outside api/public, so it cannot be opened from the web.
 */

if (PHP_SAPI !== 'cli') {
    exit;
}

require_once __DIR__ . '/../src/registration.php';
require_once __DIR__ . '/../src/captcha.php';
require_once __DIR__ . '/helpers.php';

$db = db();
$run = bin2hex(random_bytes(4));
$emails = ["apitest-$run-a@example.test", "apitest-$run-b@example.test"];
$captchaIds = [];
$lastEvent = (int) $db->query('SELECT COALESCE(MAX(id), 0) FROM rate_limit_events')->fetchColumn();
$usersBefore = (int) $db->query('SELECT COUNT(*) FROM users')->fetchColumn();

// A pending registration with a known token and code, as register.php stores it.
function seed_pending(string $email, string $token, string $code, int $minutes = 10): void
{
    db()->prepare('DELETE FROM email_verifications WHERE email = ?')->execute([$email]);
    db()->prepare(
        'INSERT INTO email_verifications
            (email, full_name, password_hash, code_hash, expires_at, last_sent_at)
         VALUES (?, ?, ?, ?, UTC_TIMESTAMP() + INTERVAL ? MINUTE, UTC_TIMESTAMP())'
    )->execute([$email, 'API Test', password_hash('abcd1234', PASSWORD_DEFAULT), pack_code_hash($token, $code), $minutes]);
}

function user_row(string $email): ?array
{
    $query = db()->prepare('SELECT * FROM users WHERE email = ?');
    $query->execute([$email]);
    return $query->fetch() ?: null;
}

try {
    echo "CAPTCHA\n";
    [$status, $body] = call('GET', 'auth/captcha.php');
    $captchaIds[] = $body['captcha_id'] ?? '';
    $png = base64_decode($body['image'] ?? '', true);
    check('returns a PNG picture and an id', $status === 200 && $png !== false && substr($png, 1, 3) === 'PNG' && strlen($body['captcha_id']) === 32);
    check('never returns the answer', array_keys($body) === ['status', 'captcha_id', 'image', 'expires_in']);

    $make = function (string $answer, int $seconds) use ($db, &$captchaIds): string {
        $id = bin2hex(random_bytes(16));
        $captchaIds[] = $id;
        $db->prepare('INSERT INTO captcha_challenges (id, answer_hash, expires_at) VALUES (?, ?, UTC_TIMESTAMP() + INTERVAL ? SECOND)')
            ->execute([$id, captcha_hash($id, $answer), $seconds]);
        return $id;
    };
    $id = $make('ABCD2', 300);
    check('right answer accepted, any letter case', captcha_consume($id, ' abcd2 '));
    check('same challenge cannot be used twice', !captcha_consume($id, 'ABCD2'));
    $id = $make('ABCD2', 300);
    check('wrong answer rejected', !captcha_consume($id, 'ZZZZZ'));
    check('a wrong try also uses it up', !captcha_consume($id, 'ABCD2'));
    check('expired challenge rejected', !captcha_consume($make('ABCD2', -1), 'ABCD2'));
    check('unknown id rejected', !captcha_consume(str_repeat('0', 32), 'ABCD2'));

    echo "Request checks\n";
    $good = ['full_name' => 'API Test', 'email' => $emails[0], 'password' => 'abcd1234'];
    foreach ([
        'full_name' => ['full_name' => 'x'],
        'email' => ['email' => 'not-an-email'],
        'password' => ['password' => 'abcdefgh'],
    ] as $field => $change) {
        [$status, $body] = call('POST', 'auth/register.php', array_merge($good, $change));
        check("bad $field refused by the server", $status === 422 && ($body['field'] ?? '') === $field);
    }
    check('73-byte password refused', registration_problem('API Test', $emails[0], str_repeat('a1', 36) . 'a') !== null);
    check('GET not allowed on register', call('GET', 'auth/register.php')[0] === 405);
    check('non-JSON type refused', call('POST', 'auth/register.php', null, ['Content-Type: text/plain'])[0] === 415);
    check('broken JSON refused', call('POST', 'auth/register.php', '{oops')[0] === 400);

    $configured = smtp_is_configured(load_config());
    if (!$configured) {
        [$status, $body] = call('POST', 'auth/register.php', $good);
        check('without SMTP settings nothing is faked (503)', $status === 503 && $body['code'] === 'email_not_configured');
        check('...and nothing is stored', find_pending($emails[0]) === null && user_row($emails[0]) === null);
    }

    $origin = load_config()['allowed_origin'] ?? '';
    [$status, , $headers] = call('OPTIONS', 'auth/register.php', null, ["Origin: $origin"]);
    check('browser preflight allowed for the app origin', $status === 204 && stripos($headers, "Access-Control-Allow-Origin: $origin") !== false);
    [, , $headers] = call('OPTIONS', 'auth/register.php', null, ['Origin: http://evil.example']);
    check('preflight gives no access to other origins', stripos($headers, 'Access-Control-Allow-Origin') === false);

    echo "Email verification\n";
    [$a, $b] = $emails;
    $token = bin2hex(random_bytes(16));
    seed_pending($a, $token, '123456');
    check('a pending sign-up is not yet an account', user_row($a) === null);

    $verify = fn(string $email, string $t, string $code) => call('POST', 'auth/verify.php', ['email' => $email, 'registration_token' => $t, 'code' => $code]);

    [$status] = $verify($a, 'someone-else', '123456');
    check('right code but wrong token refused', $status === 410 && user_row($a) === null);
    [$status, $body] = $verify($a, $token, '000000');
    check('wrong code refused and counted', $status === 422 && (int) find_pending($a)['attempts'] === 1);
    [$status] = $verify($a, $token, '123456');
    $user = user_row($a);
    check('right code creates the account', $status === 201 && $user !== null);
    check('account is a normal verified user', $user['role'] === 'user' && (int) $user['is_tutor'] === 0 && $user['email_verified_at'] !== null);
    check('password stored as a hash', $user['password_hash'] !== 'abcd1234' && password_verify('abcd1234', $user['password_hash']));
    check('pending row removed', find_pending($a) === null);
    check('code cannot be reused', $verify($a, $token, '123456')[0] === 410);

    seed_pending($a, $token, '654321');
    [$status, $body] = $verify($a, $token, '654321');
    check('duplicate email blocked at account creation', $status === 409 && $body['code'] === 'email_taken');
    check('duplicate detected before sending a code', email_has_account($a) && email_has_account(strtoupper($a)));

    seed_pending($b, $token, '123456', -1);
    [$status, $body] = $verify($b, $token, '123456');
    check('expired code refused', $status === 410 && $body['code'] === 'code_expired' && user_row($b) === null);

    seed_pending($b, $token, '123456');
    for ($i = 0; $i < CODE_MAX_ATTEMPTS; $i++) {
        [$status, $body] = $verify($b, $token, '999999');
    }
    check('fifth wrong code locks it', $status === 429 && $body['code'] === 'too_many_attempts');
    check('even the right code is then refused', $verify($b, $token, '123456')[0] === 429 && user_row($b) === null);
} finally {
    foreach ($emails as $email) {
        $db->prepare('DELETE FROM email_verifications WHERE email = ?')->execute([$email]);
        $db->prepare('DELETE FROM users WHERE email = ?')->execute([$email]);
    }
    foreach ($captchaIds as $id) {
        $db->prepare('DELETE FROM captcha_challenges WHERE id = ?')->execute([$id]);
    }
    $db->prepare('DELETE FROM rate_limit_events WHERE id > ?')->execute([$lastEvent]);
}

finish($usersBefore);
