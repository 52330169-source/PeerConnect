<?php
declare(strict_types=1);

// POST: deletes this session on the server, so its token stops working.
require_once __DIR__ . '/../../src/auth.php';

start_endpoint('POST');
$user = require_auth();
db()->prepare('DELETE FROM auth_tokens WHERE id = ?')->execute([$user['token_id']]);
send_json(200, ['status' => 'ok']);
