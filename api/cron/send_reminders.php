<?php
declare(strict_types=1);

/*
 * Sends the reminders that are due. Run it on a schedule (see docs/reminders.md).
 *
 *   php api/cron/send_reminders.php             send once
 *   php api/cron/send_reminders.php --dry-run   only count, send nothing
 *   php api/cron/send_reminders.php --watch     send every minute until stopped
 *
 * Add --only=a@x.com,b@y.com to email nobody but those addresses (testing).
 */

if (PHP_SAPI !== 'cli') {
    exit; // never reachable from the web
}

require_once __DIR__ . '/../src/config.php';
require_once __DIR__ . '/../src/mailer.php';
require_once __DIR__ . '/../src/reminders.php';

$options = array_slice($argv, 1);
$config = load_config();
$timezone = $config['timezone'] ?? 'Asia/Beirut';

$only = [];
foreach ($options as $option) {
    if (str_starts_with($option, '--only=')) {
        $only = array_values(array_filter(array_map('trim', explode(',', substr($option, 7)))));
        if (!$only) {
            fwrite(STDERR, "--only needs at least one address.\n");
            exit(1);
        }
    } elseif (!in_array($option, ['--dry-run', '--watch'], true)) {
        // A typo must not turn a careful run into a send to everyone.
        fwrite(STDERR, "Unknown option. Nothing was sent.\n");
        exit(1);
    }
}

if (in_array('--dry-run', $options, true)) {
    $due = due_reminders(db(), [], $only);
    echo count($due), " reminder(s) due. Nothing was sent.\n";
    foreach ($due as $r) {
        echo "  {$r['role']}: ", mask_email($r['email']), " - {$r['subject']}\n";
    }
    exit;
}
if (!smtp_is_configured($config)) {
    fwrite(STDERR, "SMTP is not configured; no reminders sent.\n");
    exit(1);
}

$send = fn(string $email, string $name, string $subject, string $body): bool
    => send_email($config, $email, $name, $subject, $body);

do {
    $result = send_reminders(db(), $send, $timezone, [], $only);
    // Counts only: addresses and names stay out of logs.
    echo gmdate('Y-m-d H:i:s'), " UTC  sent {$result['sent']}, failed {$result['failed']}\n";
    $watch = in_array('--watch', $options, true);
    if ($watch) {
        sleep(60);
    }
} while ($watch);
