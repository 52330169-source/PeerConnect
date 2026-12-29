# Status and testing report (29 December 2026)

PeerConnect is finished as a **Chrome** application running on local XAMPP.

**Decision:** development is Chrome only. No Android tools are installed and no
APK is built.

## Not completed

| Item | State |
|---|---|
| **Physical-phone deployment and demonstration** | **Not completed.** The specification requires it. |
| **Android notifications** | **Not completed.** Code and setup exist but were never built or run. |
| PHP API and MySQL hosted online | **Not completed**; [deployment prepared](deployment.md) |
| Automatic reminder schedule | **Not completed**; the script was run by hand |

The Android project is kept unchanged for possible later use.

## Completed

- **Source on GitHub:** `main` pushed to a private repository. The instructor
  still needs access.
- **Real email reminders:** both test emails were received.

## Automated tests

| Suite | Passed |
|---|---|
| Registration and email verification | 31 |
| Login, sessions, roles | 44 |
| Tutor registration and availability | 46 |
| Search, booking, cancellation, simultaneous requests | 37 |
| Admin | 28 |
| Reminders (no email sent) | 17 |
| Flutter (1 live test skipped) | 47 |

`flutter analyze` reports no issues and `database/checks.sql` returns no rows.

## Manual tests in Chrome

| Scenario | Result |
|---|---|
| Registration with real email code, login, persistence, logout | Passed |
| Tutor registration, sessions, overlap rejection, edit, remove | Passed |
| Student search, booking, cancellation; tutor sees the student | Passed |
| Second tutor (room clash, full session seen by another user) | **Not manually tested** (covered by automated tests) |
| Admin account promotion | Done; only that account changed |
| Student, Tutor and Admin panels | Passed |
| Reminder email to two test addresses | Passed: both received; a second run sent nothing |

The reminders were sent by hand 31 minutes before the session.

## Other checks

- The production web build compiles and shows the welcome screen. It has not
  been connected to a server, because a release build needs HTTPS.
- The database has only run on MariaDB 10.4, not on MySQL.

## Known limitations

- Tutors cannot stop being tutors or cancel a session that has bookings.
- Filtering by time window requires choosing a date.
- In a browser the login token is stored less safely than on a phone.
- Top-helper figures count bookings, not attendance.

## To confirm with the instructor

- The submission deadline: the specification says 11-14 December.
- Whether a web version can be accepted instead of a phone app.
- Whether MariaDB is acceptable.
