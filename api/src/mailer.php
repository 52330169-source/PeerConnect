<?php
declare(strict_types=1);

require_once __DIR__ . '/lib/PHPMailer/Exception.php';
require_once __DIR__ . '/lib/PHPMailer/PHPMailer.php';
require_once __DIR__ . '/lib/PHPMailer/SMTP.php';

use PHPMailer\PHPMailer\PHPMailer;

// The SMTP settings with copy-and-paste slips removed: spaces around values,
// and the spaces Google puts between the groups of an app password.
function smtp_settings(array $config): array
{
    $smtp = $config['smtp'] ?? [];
    foreach (['host', 'username', 'password', 'from_email'] as $key) {
        $smtp[$key] = trim((string) ($smtp[$key] ?? ''));
    }
    if (strcasecmp($smtp['host'], 'smtp.gmail.com') === 0) {
        $smtp['password'] = str_replace(' ', '', $smtp['password']);
    }
    return $smtp;
}

// A PHPMailer set up for our provider. The connection is always encrypted.
function smtp_client(array $config): PHPMailer
{
    $smtp = smtp_settings($config);
    $mail = new PHPMailer(true);
    $mail->isSMTP();
    $mail->Host = $smtp['host'];
    $mail->Port = (int) ($smtp['port'] ?? 587);
    $mail->SMTPAuth = true;
    $mail->Username = $smtp['username'];
    $mail->Password = $smtp['password'];
    $mail->SMTPSecure = ($smtp['encryption'] ?? '') === 'ssl'
        ? PHPMailer::ENCRYPTION_SMTPS
        : PHPMailer::ENCRYPTION_STARTTLS;
    $mail->Timeout = 15;
    $mail->CharSet = PHPMailer::CHARSET_UTF8;
    return $mail;
}

// True only when every SMTP setting needed to send real email is filled in.
function smtp_is_configured(array $config): bool
{
    $smtp = smtp_settings($config);
    foreach (['host', 'username', 'password', 'from_email'] as $key) {
        if (empty($smtp[$key])) {
            return false;
        }
    }
    return in_array($smtp['encryption'] ?? '', ['tls', 'ssl'], true);
}

// Sends one plain-text message through the real mail provider. Returns false
// if the provider did not accept it.
function send_email(array $config, string $toEmail, string $toName, string $subject, string $body): bool
{
    $smtp = smtp_settings($config);
    $mail = smtp_client($config);
    try {
        $mail->setFrom($smtp['from_email'], $smtp['from_name'] ?? 'PeerConnect');
        $mail->addAddress($toEmail, $toName);
        $mail->Subject = $subject;
        // Plain text only, so nothing a user typed is treated as HTML.
        $mail->Body = $body;
        $mail->send();
        return true;
    } catch (\Throwable $e) {
        // The reason goes to the server log only, never to the app.
        error_log('PeerConnect mail error: ' . $mail->ErrorInfo);
        return false;
    }
}

function send_verification_email(
    array $config,
    string $toEmail,
    string $toName,
    string $code,
    int $minutes
): bool {
    return send_email(
        $config,
        $toEmail,
        $toName,
        'Your PeerConnect verification code',
        "Hello,\n\n"
            . "Your PeerConnect verification code is: $code\n\n"
            . "It expires in $minutes minutes. If you did not try to create an "
            . "account, you can ignore this email.\n"
    );
}
