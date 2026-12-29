# Manual end-to-end test (XAMPP and Chrome)

Start Apache and MySQL in the XAMPP Control Panel (never use a Stop button for
MySQL), then in `app/`:

    . ..\scripts\android-env.ps1
    flutter run -d chrome --web-hostname=localhost --web-port=5050 --dart-define-from-file=config/api.web.example.json

## Test accounts

Gmail delivers `name+anything@gmail.com` to your own inbox, and the app treats
each as a different account. Use a different password for testing than your own.

| Account | Role |
|---|---|
| `name+tutor@gmail.com` | peer tutor |
| `name+student@gmail.com` | student |
| `name+tutor2@gmail.com` | second tutor, also a second student |
| `name+admin@gmail.com` | administrator |

The administrator registers like anyone else, then is promoted once:

    D:\xampp\php\php.exe api\tools\make_admin.php name+admin@gmail.com

## Workflow

| # | Who | Do | Expect |
|---|---|---|---|
| 1 | tutor | register (try one wrong CAPTCHA and one wrong email code first), log in | refusals, then the student panel |
| 2 | tutor | Become a peer tutor, choose two subjects | Peer Tutor panel |
| 3 | tutor | New session: tomorrow 16:00-17:00, Study Room A, 1 seat | listed |
| 4 | tutor | Add a second one 16:30-17:30 | Room A shown booked; another room refused: already tutoring |
| 5 | tutor | Seats: press + in Room A | stops at 4, the room's capacity |
| 6 | tutor2, student | register both accounts (do not make tutor2 a tutor yet) | verified accounts |
| 7 | student | Find a session: tomorrow, 4-6 PM; open tutor's session, reserve | tutor, room, seats; then 0 seats left |
| 8 | tutor2 | Student panel, search tomorrow 4-6 PM | the full session is not offered |
| 9 | tutor2 | become tutor, New session tomorrow 16:30-17:30 | Room A marked booked; Study Room B works |
| 10 | student | search tomorrow 4-6 PM | neither full nor overlapping sessions offered |
| 11 | tutor | Refresh | student's name, "Locked", no Edit or Remove |
| 12 | student | Cancel, search again, then reserve tutor2's session | History shows it; both offered; one upcoming |
| 13 | admin | Tutor directory | both tutors, subjects, sessions |
| 14 | admin | Reservation history: each filter | only matching rows; the cancelled one under Past |
| 15 | admin | Top helpers chart, each measure | bars from finished sessions |
| 16 | any | log in, press F5, close the tab and reopen | still logged in |
| 17 | any | log out, press F5 | stays logged out |

## Email reminder

1. tutor: create a session starting 20 to 55 minutes from now.
2. student: reserve it.
3. From the project folder, with your two addresses:

       D:\xampp\php\php.exe api\cron\send_reminders.php --dry-run --only=name+tutor@gmail.com,name+student@gmail.com

   It lists two masked recipients and sends nothing.
4. Run it again without `--dry-run`: two emails arrive.
5. Once more: `sent 0`.

Demo accounts are never emailed. `--only` limits a run to the addresses given.

## On a physical phone

See `reminders.md`. Not yet possible: the Android build is still paused.
