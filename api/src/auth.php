<?php
declare(strict_types=1);

require_once __DIR__ . '/request.php';

// A login lasts exactly this long. Using the app does not extend it.
const SESSION_SECONDS = 86400;

// The panels a user may open. It is worked out from the database on every
// request, never from anything the app sends.
function user_panels(array $user): array
{
    if ($user['role'] === 'admin') {
        return ['admin'];
    }
    return (int) $user['is_tutor'] === 1 ? ['tutor', 'student'] : ['student'];
}

function public_user(array $user): array
{
    return [
        'id' => (int) $user['id'],
        'full_name' => $user['full_name'],
        'email' => $user['email'],
        'panels' => user_panels($user),
    ];
}

// Creates a session and returns the token. Only its SHA-256 is stored, so a
// copy of the database cannot be used to log in.
function create_session(int $userId): string
{
    $token = bin2hex(random_bytes(32));
    $db = db();
    $db->exec('DELETE FROM auth_tokens WHERE expires_at <= UTC_TIMESTAMP()');
    $db->prepare(
        'INSERT INTO auth_tokens (user_id, token_hash, created_at, expires_at)
         VALUES (?, ?, UTC_TIMESTAMP(), UTC_TIMESTAMP() + INTERVAL ' . SESSION_SECONDS . ' SECOND)'
    )->execute([$userId, hash('sha256', $token)]);
    return $token;
}

// The token from the "Authorization: Bearer ..." header, or ''.
function bearer_token(): string
{
    $header = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
    if ($header === '' && function_exists('getallheaders')) {
        foreach (getallheaders() as $name => $value) {
            if (strcasecmp($name, 'Authorization') === 0) {
                $header = $value;
            }
        }
    }
    return preg_match('/^Bearer ([a-f0-9]{64})$/', $header, $m) ? $m[1] : '';
}

// Stops with 401 unless the request carries a live session. Returns the user.
function require_auth(): array
{
    $token = bearer_token();
    if ($token !== '') {
        $query = db()->prepare(
            'SELECT u.*, t.id AS token_id,
                    TIMESTAMPDIFF(SECOND, UTC_TIMESTAMP(), t.expires_at) AS seconds_left
             FROM auth_tokens t JOIN users u ON u.id = t.user_id
             WHERE t.token_hash = ? AND t.expires_at > UTC_TIMESTAMP()'
        );
        $query->execute([hash('sha256', $token)]);
        $user = $query->fetch();
        if ($user) {
            return $user;
        }
    }
    send_error(401, 'Please log in again.', 'session_invalid');
}

// Stops with 403 unless the logged-in user may open this panel.
function require_panel(string $panel): array
{
    $user = require_auth();
    if (!in_array($panel, user_panels($user), true)) {
        send_error(403, 'You are not allowed to open this page.', 'forbidden');
    }
    return $user;
}
