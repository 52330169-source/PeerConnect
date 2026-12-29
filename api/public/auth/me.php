<?php
declare(strict_types=1);

// GET: the logged-in user's profile and how long the session still lasts.
require_once __DIR__ . '/../../src/auth.php';

start_endpoint('GET');
$user = require_auth();
send_json(200, [
    'status' => 'ok',
    'expires_in' => (int) $user['seconds_left'],
    'user' => public_user($user),
]);
