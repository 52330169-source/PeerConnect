<?php
declare(strict_types=1);

/*
 * Checks that a server is ready to run PeerConnect. Command line only; prints
 * no passwords or keys.
 *
 *   php tools/check_server.php
 */

if (PHP_SAPI !== 'cli') {
    exit;
}

$problems = 0;
function report(bool $ok, string $what): void
{
    global $problems;
    $problems += $ok ? 0 : 1;
    echo $ok ? 'OK    ' : 'CHECK ', $what, "\n";
}

report(PHP_VERSION_ID >= 80100, 'PHP 8.1 or newer (found ' . PHP_VERSION . ')');
foreach (['pdo_mysql', 'gd', 'mbstring', 'openssl'] as $extension) {
    report(extension_loaded($extension), "PHP extension $extension");
}
report(is_file(__DIR__ . '/../config.php'), 'config.php exists');

try {
    require_once __DIR__ . '/../src/database.php';
    require_once __DIR__ . '/../src/mailer.php';
    $config = load_config();
    $version = (string) db()->query('SELECT VERSION()')->fetchColumn();
    report(true, 'database connection');
    report(
        !str_contains($version, 'MariaDB') && version_compare($version, '8.0.16', '>='),
        "Oracle MySQL 8.0.16 or newer (found $version)"
    );
    $objects = (int) db()->query(
        'SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE()'
    )->fetchColumn();
    report($objects === 14, "13 tables and 1 view from schema.sql (found $objects)");
    report(smtp_is_configured($config), 'email (SMTP) settings are filled in');
    report(($config['allowed_origin'] ?? '') === '', 'allowed_origin is empty (web app on the same site)');
    report(in_array($config['timezone'] ?? 'Asia/Beirut', timezone_identifiers_list(), true), 'time zone is valid');
} catch (Throwable $e) {
    // The message may name the host or user, so only its type is shown.
    report(false, 'database or settings (' . get_class($e) . ')');
}

echo $problems === 0 ? "Ready.\n" : "$problems item(s) to check.\n";
exit($problems === 0 ? 0 : 1);
