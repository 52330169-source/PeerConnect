<?php
declare(strict_types=1);

// GET: returns a new CAPTCHA picture (base64 PNG) and its id.
require_once __DIR__ . '/../../src/request.php';
require_once __DIR__ . '/../../src/captcha.php';

start_endpoint('GET');
rate_limit('captcha', client_ip(), 60, 600);

$captcha = captcha_create();
send_json(200, [
    'status' => 'ok',
    'captcha_id' => $captcha['id'],
    'image' => base64_encode($captcha['png']),
    'expires_in' => CAPTCHA_SECONDS,
]);
