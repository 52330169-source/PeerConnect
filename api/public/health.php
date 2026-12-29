<?php
declare(strict_types=1);

// GET health.php - checks that PHP is running and can reach MySQL.
require_once __DIR__ . '/../src/database.php';
require_once __DIR__ . '/../src/response.php';

ini_set('display_errors', '0');

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    header('Allow: GET');
    send_json(405, ['status' => 'error', 'message' => 'Method not allowed']);
}

try {
    db()->query('SELECT 1');
    send_json(200, ['status' => 'ok', 'database' => 'connected']);
} catch (Throwable $e) {
    // Details go to the server log only, never to the client.
    error_log('Health check failed: ' . $e->getMessage());
    send_json(503, ['status' => 'error', 'database' => 'unavailable']);
}
