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
 * Add --log to write the result to logs/reminders.log (for Task Scheduler).
 *
 * Demo accounts and example/test addresses are never emailed.
 */

if (PHP_SAPI !== 'cli') {
    exit; // never reachable from the web
}

require_once __DIR__ . '/../src/config.php';
require_once __DIR__ . '/../src/mailer.php';
require_once __DIR__ . '/../src/reminders.php';

$options = array_slice($argv, 1);

// Prints a line and, with --log, also keeps it in a file (a scheduled task has
// no window). Lines hold counts and error types only, never addresses.
function report(string $line): void
{
    global $options;
    echo $line, "\n";
    if (in_array('--log', $options, true)) {
        $folder = __DIR__ . '/../../logs';
        is_dir($folder) || mkdir($folder);
        $file = "$folder/reminders.log";
        if (is_file($file) && filesize($file) > 500000) {
            rename($file, "$folder/reminders.old.log");
        }
        file_put_contents($file, date('Y-m-d H:i:s ') . "$line\n", FILE_APPEND | LOCK_EX);
    }
}

set_exception_handler(function (Throwable $e): void {
    // Usually MariaDB is not running. The message could name the host or user.
    report('error: ' . get_class($e) . ' (is MariaDB running?)');
    exit(1);
});

$config = load_config();
$timezone = $config['timezone'] ?? 'Asia/Beirut';
date_default_timezone_set($timezone);

$only = [];
foreach ($options as $option) {
    if (str_starts_with($option, '--only=')) {
        $only = array_values(array_filter(array_map('trim', explode(',', substr($option, 7)))));
        if (!$only) {
            fwrite(STDERR, "--only needs at least one address.\n");
            exit(1);
        }
    } elseif (!in_array($option, ['--dry-run', '--watch', '--log'], true)) {
        // A typo must not turn a careful run into a send to everyone.
        fwrite(STDERR, "Unknown option. Nothing was sent.\n");
        exit(1);
    }
}

if (in_array('--dry-run', $options, true)) {
    $due = due_reminders(db(), [], $only, true);
    echo count($due), " reminder(s) due. Nothing was sent.\n";
    foreach ($due as $r) {
        echo "  {$r['role']}: ", mask_email($r['email']), " - {$r['subject']}\n";
    }
    exit;
}
if (!smtp_is_configured($config)) {
    report('error: SMTP is not configured; no reminders sent.');
    exit(1);
}

$send = fn(string $email, string $name, string $subject, string $body): bool
    => send_email($config, $email, $name, $subject, $body);

do {
    $result = send_reminders(db(), $send, $timezone, [], $only, true);
    // Counts only: addresses and names stay out of logs.
    report("sent {$result['sent']}, failed {$result['failed']}");
    $watch = in_array('--watch', $options, true);
    if ($watch) {
        sleep(60);
    }
} while ($watch);
