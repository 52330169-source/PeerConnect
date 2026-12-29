<?php
declare(strict_types=1);

/*
 * Checks that the mail provider accepts the settings in api/config.php.
 * It signs in and disconnects: no email is sent. No setting is printed.
 *
 *   D:\xampp\php\php.exe api\tests\smtp_login_test.php
 */

if (PHP_SAPI !== 'cli') {
    exit;
}

require_once __DIR__ . '/../src/config.php';
require_once __DIR__ . '/../src/mailer.php';

$config = load_config();
if (!smtp_is_configured($config)) {
    echo "FAIL: some SMTP settings in api/config.php are empty.\n";
    exit(1);
}

$smtp = smtp_settings($config);
if (strcasecmp($smtp['host'], 'smtp.gmail.com') === 0
    && !preg_match('/^[a-zA-Z]{16}$/', $smtp['password'])) {
    echo "WARNING: the password is not a Google app password (16 letters).\n";
}

$mail = smtp_client($config);
$reason = 'could not sign in.';
try {
    if ($mail->smtpConnect()) {
        echo "OK: the mail provider accepted the sign-in.\n";
        $mail->smtpClose();
        exit(0);
    }
} catch (\Throwable $e) {
    // Shown only in this terminal. It holds the provider's reply, not secrets.
    $reason = trim($e->getMessage());
}
echo 'FAIL: ', $reason, "\n";
exit(1);
