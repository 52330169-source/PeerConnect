# Publishing: GitHub and online hosting

Prepared, **not done**: nothing has been uploaded anywhere.

## GitHub

`.gitignore` keeps out `config.php`, database dumps, build output and the course
PDF. Before the first push:

1. Set a private commit address if you do not want yours public (GitHub >
   Settings > Emails), then `git config user.email <that address>`.
2. `git add -A`, then `git status` and read the list.
3. Commit, create an empty repository on GitHub, add it as `origin`, push.

## What the host must provide

- HTTPS on your address.
- PHP 8.1+ with `pdo_mysql`, `gd`, `mbstring`, `openssl`.
- **MySQL** 8.0.16+. Ask the instructor before using MariaDB.
- Command-line cron jobs (for reminders).
- Outgoing SMTP on port 587.
- A home folder above the web root, for `src/` and `config.php`.

The schema and queries have run on MariaDB 10.4 only. Run every step below
before relying on them with MySQL.

## Steps

1. Build the package: `.\scripts\build-deploy.ps1 -ApiUrl https://your-site/`
2. Upload the **contents** of `dist\server`: `public_html\` to the web root;
   `src`, `cron`, `tools` and `config.example.php` to the folder above it.
3. On the server, copy `config.example.php` to `config.php` and fill it in.
   Leave `allowed_origin` empty. Never send these values to anyone.
4. Create an empty database; import `database/schema.sql`, then optionally
   `seed.sql` (demo rows that cannot log in; its session dates are fixed, so
   move them forward if they are in the past).
5. Run `php tools/check_server.php`.
6. From your PC: `.\scripts\smoke-test.ps1 -BaseUrl https://your-site/`
7. Open `https://your-site/app/`, register, and log in.
8. Admin: register a separate account, then `php tools/make_admin.php <email>`.
   Without a shell, run in the database panel:
   `UPDATE users SET role = 'admin' WHERE email = '<email>' AND is_tutor = 0;`
9. Cron: `*/5 * * * * php /home/you/cron/send_reminders.php`
10. Run `database/checks.sql`: it must return no rows.

Do not upload your local database dump: it holds real accounts.

## Check after uploading

- Login survives a page reload (the host passes the login header to PHP).
- "Use a secure (HTTPS) connection" on an HTTPS address means the host is
  behind a proxy that hides HTTPS from PHP; `request_is_safe()` in
  `src/request.php` then needs the host's documented setting.
- If everyone shares one rate limit, the host is hiding visitors' addresses.
