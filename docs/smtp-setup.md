# Email (SMTP) setup

The API emails a real verification code before it creates an account. Until the
settings below are filled in, registration answers "Email sending is not set up
on the server yet" and stores nothing.

## Choose a provider

| Provider | host | port / encryption | username | password |
|---|---|---|---|---|
| Gmail | `smtp.gmail.com` | 587 / `tls` | your Gmail address | a 16-letter *app password* (needs 2-Step Verification: <https://myaccount.google.com/apppasswords>) |
| Brevo (free plan) | `smtp-relay.brevo.com` | 587 / `tls` | the SMTP login shown by Brevo | an SMTP key |

For `from_email` use your Gmail address, or the sender you verified in Brevo.
Check the provider's current settings and limits on its own pages.

## Fill in the settings yourself

1. Open `api/config.php` (your private file, ignored by Git) in Notepad.
2. In the `'smtp' => [ ... ]` block, put your values between the quotes.
3. Save. No restart is needed.

Rules:

- Never put real values in `config.example.php`, in the Flutter app, in chat or
  on GitHub.
- `config.php` must stay outside `api/public/`, so no URL can reach it.
- Use a key or app password that you can revoke, not your account password.

## Check the settings

This signs in to the provider without sending an email:

```
D:\xampp\php\php.exe api\tests\smtp_login_test.php
```

Gmail's "Application-specific password required" means your normal password was
entered. Use a 16-letter app password.

## If the email does not arrive

The app only says the email could not be sent. The reason is written to
`D:\xampp\apache\logs\error.log` on a line starting `PeerConnect mail error`.
Also check the spam folder.

## Library

PHPMailer 7.5.0 (LGPL 2.1) is included in `api/src/lib/PHPMailer/`.
