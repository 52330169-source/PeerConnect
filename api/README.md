# PeerConnect API

```
config.example.php   copy to config.php on the server (never commit it)
public/              the only web-accessible folder
  health.php         GET: is PHP up and can it reach MySQL?
  auth/              registration (see below)
  student/ tutor/ admin/ reminders/   panel endpoints
src/                 shared code
cron/                scheduled reminder job
tests/               command-line tests (do not upload)
```

## Deploying (Phase 1B)

1. Upload `public/`, `src/`, `.htaccess` to the host over SFTP.
2. Set the site's web root to `api/public` and turn on HTTPS.
3. Create `api/config.php` on the server from `config.example.php`.
4. Import `../database/schema.sql`, then optionally `../database/seed.sql`.
5. Open `https://<your-site>/health.php`. Expected:
   `{"status":"ok","database":"connected"}`

If the web root cannot be changed, upload the whole `api` folder and use
`https://<your-site>/api/public` as the base URL. Then check that
`https://<your-site>/api/src/config.php` is refused.

## Registration endpoints

| Endpoint | Sends | Gets |
|---|---|---|
| `GET auth/captcha.php` | | `captcha_id`, `image` (base64 PNG), lasts 5 minutes, one try |
| `POST auth/register.php` | `full_name`, `email`, `password`, `captcha_id`, `captcha_answer` | `registration_token`; a 6-digit code is emailed |
| `POST auth/resend.php` | `email`, `registration_token` | a new code (wait 60 s, 5 per hour) |
| `POST auth/verify.php` | `email`, `registration_token`, `code` | 201: the account is created |

Errors are `{"status":"error","code":"...","message":"..."}`. A code lasts 10
minutes and allows 5 wrong tries. Run the tests (Apache and MySQL started) with
`D:\xampp\php\php.exe api\tests\auth_api_test.php`.

## Login and sessions

| Endpoint | Sends | Gets |
|---|---|---|
| `POST auth/login.php` | `email`, `password`, `captcha_id`, `captcha_answer` | `token`, `expires_in` (86400), `user` |
| `GET auth/me.php` | `Authorization: Bearer <token>` | `user`, seconds left |
| `POST auth/logout.php` | `Authorization: Bearer <token>` | the session is deleted |
| `GET student/ tutor/ admin/dashboard.php` | `Authorization: Bearer <token>` | panel numbers, or 403 for another role |

A session lasts 24 hours from login and is not extended by use. Plain HTTP is
accepted only from the same computer; anything else needs HTTPS. Login allows 5
wrong passwords per account and computer in 15 minutes. Run
`D:\xampp\php\php.exe api\tests\session_api_test.php`.

## Giving someone a role

There is no way to choose a role in the app: registration always creates a
student. The owner of the database changes it (for your own account):

```sql
UPDATE users SET is_tutor = 1 WHERE email = 'you@example.com';              -- peer tutor
UPDATE users SET role = 'admin', is_tutor = 0 WHERE email = 'you@example.com'; -- admin
```

## Peer tutor endpoints

All need `Authorization: Bearer <token>`. Times are UTC, `2027-03-05T09:15:00Z`.

| Endpoint | Does |
|---|---|
| `GET tutor/profile.php` | subjects, with the ones you teach |
| `POST tutor/profile.php` | `subject_ids`, `bio`: register as tutor or change subjects |
| `GET tutor/options.php` | your subjects and the rooms; `?start=&end=&slot=` marks busy rooms |
| `GET tutor/slots.php` | your sessions with booked students' names |
| `POST tutor/slot_save.php` | `subject_id`, `room_id`, `start_at`, `end_at`, `capacity`; `id` edits |
| `POST tutor/slot_remove.php` | `id` |

A session with bookings, or already started, cannot be edited or removed. Run
`D:\xampp\php\php.exe api\tests\tutor_api_test.php` (back up the database first).

## Student, admin and reminder endpoints

| Endpoint | Does |
|---|---|
| `GET student/search.php` | bookable sessions; `subject_id`, `from`, `to` |
| `GET student/session.php?id=` | tutor, room, seats left, whether you can book |
| `POST student/reserve.php` | `slot_id` |
| `POST student/cancel.php` | `slot_id` (before it starts) |
| `GET student/reservations.php` | upcoming and history |
| `GET admin/tutors.php` | tutor directory with declared sessions |
| `GET admin/reservations.php` | `view`, `subject_id`, `room_id`, `from`, `to`, `offset` |
| `GET admin/analytics.php` | top helpers and students helped per subject |
| `GET reminders/upcoming.php` | your coming sessions, for phone alerts |

Tests: `booking_api_test.php`, `admin_api_test.php`, `reminder_test.php`.
Reminders: see `docs/reminders.md`.
