<?php
declare(strict_types=1);

require_once __DIR__ . '/config.php';

// Lets ONE web origin read replies, for testing the app in a browser. It is
// off unless 'allowed_origin' is set in config.php. Phones do not need it.
function send_cors_headers(): void
{
    try {
        $allowed = load_config()['allowed_origin'] ?? '';
    } catch (RuntimeException $e) {
        return; // No usable config: allow nothing.
    }
    header('Vary: Origin');
    if ($allowed !== '' && ($_SERVER['HTTP_ORIGIN'] ?? '') === $allowed) {
        header('Access-Control-Allow-Origin: ' . $allowed);
    }
}

// Sends a JSON reply and stops the script.
function send_json(int $status, array $body): void
{
    send_cors_headers();
    http_response_code($status);
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store');
    header('X-Content-Type-Options: nosniff');
    echo json_encode($body);
    exit;
}
