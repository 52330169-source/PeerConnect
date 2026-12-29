<?php
declare(strict_types=1);

// Small helpers shared by the command-line API tests.
if (PHP_SAPI !== 'cli') {
    exit;
}

const BASE = 'http://127.0.0.1/peerconnect/';

$failures = 0;
function check(string $label, bool $ok): void
{
    global $failures;
    echo ($ok ? 'PASS  ' : 'FAIL  ') . $label . PHP_EOL;
    $failures += $ok ? 0 : 1;
}

// Returns [status, decoded body, response headers as one string].
function call(string $method, string $path, $body = null, array $headers = []): array
{
    if ($body !== null) {
        $headers[] = 'Content-Type: application/json';
        $body = is_string($body) ? $body : json_encode($body);
    }
    $context = stream_context_create(['http' => [
        'method' => $method,
        'header' => implode("\r\n", $headers),
        'content' => $body ?? '',
        'ignore_errors' => true,
        'timeout' => 10,
    ]]);
    $raw = @file_get_contents(BASE . $path, false, $context);
    if ($raw === false && empty($http_response_header)) {
        exit("Cannot reach " . BASE . " - start Apache and MySQL first.\n");
    }
    preg_match('#\s(\d{3})\s#', $http_response_header[0], $m);
    return [(int) $m[1], json_decode((string) $raw, true), implode("\n", $http_response_header)];
}

// Last line of every test: the tables must be left as they were.
function finish(int $usersBefore): void
{
    global $failures;
    $now = (int) db()->query('SELECT COUNT(*) FROM users')->fetchColumn();
    check('user count is back to what it was', $now === $usersBefore);
    echo $failures === 0 ? "All tests passed.\n" : "$failures test(s) FAILED.\n";
    exit($failures === 0 ? 0 : 1);
}
