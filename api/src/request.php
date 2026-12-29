<?php
declare(strict_types=1);

require_once __DIR__ . '/response.php';
require_once __DIR__ . '/database.php';

// Common start of every endpoint: checks the HTTP method, answers the
// browser's CORS "preflight" question and turns crashes into a safe reply.
function start_endpoint(string ...$methods): void
{
    set_exception_handler(function (Throwable $e): void {
        error_log('PeerConnect API error: ' . $e->getMessage());
        send_error(500, 'Something went wrong on the server. Please try again.');
    });

    // Passwords and tokens must never cross a network unencrypted. Plain HTTP
    // is accepted only from this same computer (local development).
    if (!request_is_safe($_SERVER)) {
        send_error(403, 'Use a secure (HTTPS) connection.', 'https_required');
    }

    $actual = $_SERVER['REQUEST_METHOD'] ?? 'GET';
    if ($actual === 'OPTIONS') {
        send_cors_headers();
        header('Access-Control-Allow-Methods: GET, POST');
        header('Access-Control-Allow-Headers: Content-Type, Authorization');
        http_response_code(204);
        exit;
    }
    if (!in_array($actual, $methods, true)) {
        header('Allow: ' . implode(', ', $methods));
        send_error(405, 'This request method is not allowed.');
    }
}

function request_is_safe(array $server): bool
{
    $https = !empty($server['HTTPS']) && strtolower((string) $server['HTTPS']) !== 'off';
    return $https || in_array($server['REMOTE_ADDR'] ?? '', ['127.0.0.1', '::1'], true);
}

function send_error(int $status,string $message, string $code = 'error', array $extra = []): void
{
    send_json($status, ['status' => 'error', 'code' => $code, 'message' => $message] + $extra);
}

// Reads a small JSON object from the request body.
function read_json_body(): array
{
    if (stripos($_SERVER['CONTENT_TYPE'] ?? '', 'application/json') !== 0) {
        send_error(415, 'Send the data as JSON.');
    }
    $raw = file_get_contents('php://input', false, null, 0, 10001);
    if ($raw === false || strlen($raw) > 10000) {
        send_error(413, 'The request is too large.');
    }
    $data = json_decode($raw, true);
    if (!is_array($data)) {
        send_error(400, 'The request is not valid JSON.');
    }
    return $data;
}

function input_string(array $data, string $key): string
{
    $value = $data[$key] ?? '';
    return is_string($value) ? trim($value) : '';
}

function client_ip(): string
{
    return $_SERVER['REMOTE_ADDR'] ?? 'unknown';
}

// Counts this attempt and refuses it if there have been too many recently.
// The attempt is recorded BEFORE counting, so parallel requests cannot slip by.
function rate_limit(string $action, string $identifier, int $max, int $seconds): void
{
    $db = db();
    $db->prepare('INSERT INTO rate_limit_events (action, identifier) VALUES (?, ?)')
        ->execute([$action, $identifier]);

    $count = $db->prepare(
        'SELECT COUNT(*) FROM rate_limit_events
         WHERE action = ? AND identifier = ?
           AND created_at > UTC_TIMESTAMP() - INTERVAL ? SECOND'
    );
    $count->execute([$action, $identifier, $seconds]);
    if ((int) $count->fetchColumn() > $max) {
        send_error(429, 'Too many attempts. Please wait a while and try again.', 'rate_limited');
    }
}
