# One-hour reminders

## Email (server side, works without the app)

`api/cron/send_reminders.php` emails every student with a booking, and every
tutor with at least one student, when the session starts within 60 minutes.

- `reminder_log` has the key (user, session, channel), so nobody is emailed twice.
- A failed send is removed from the log and tried again on the next run.
- A cancelled booking is not reminded. Moving a session clears its log rows.
- Accounts that cannot log in (the seeded demo users) and example or test
  addresses are never emailed.
- A booking made less than an hour ahead is reminded on the next run.
- If the script is killed between logging and sending, that reminder is lost.
- Times in the email use `timezone` from `config.php` (default `Asia/Beirut`).

Try it on XAMPP (from the project folder):

    D:\xampp\php\php.exe api\cron\send_reminders.php --dry-run
    D:\xampp\php\php.exe api\cron\send_reminders.php --watch

Add `--only=a@x.com,b@y.com` to email nobody else while testing.

`--dry-run` only counts. `--watch` sends every minute until you press Ctrl+C.
`--log` also writes the result to `logs/reminders.log`.

## Automatic sending on this computer

`scripts/reminder-task.ps1` creates a Windows task that runs the script every
5 minutes, so reminders arrive 55 to 60 minutes ahead. Conditions and controls
are in [run.md](run.md).

On the online host, schedule it every 5 minutes (reminders then arrive 55 to 60
minutes ahead):

    */5 * * * * php /path/to/api/cron/send_reminders.php

The host must offer command-line cron jobs.

## Phone notifications (Android)

The app schedules a local notification one hour before each session, using
`flutter_local_notifications` 22.x (23.x needs Android SDK 37).

- Rescheduled after login, after booking changes and when the app is reopened;
  cleared at logout.
- A tutor's phone learns about a new booking only the next time the app is
  opened. Email is the reminder that does not depend on that.
- Android may delay an alert by a few minutes (no exact-alarm permission).

**Not yet built or tested on a device.** To check on a physical phone:

1. The debug build succeeds (desugaring and the manifest entries are new).
2. The notification permission is asked for on Android 13 and later.
3. An alert appears with the app closed, and again after a phone restart.
4. Cancelling a booking removes its alert; so does logging out.
5. Battery saver does not stop it on your phone model.

If the Kotlin build fails because the project is on C: and packages are on D:,
add `kotlin.incremental=false` to `app/android/gradle.properties`.
