# Project report (29 December 2026)

PeerConnect is finished as a **local demonstration in Chrome**, with the PHP API
and database on XAMPP. The instructor accepted this (as reported by the
student).

## Features

| Area | Delivered |
|---|---|
| Accounts | CAPTCHA, email-verified registration, 24-hour sessions, logout |
| Student | Search by subject, date and time; reserve, cancel, history |
| Peer tutor | Register, choose subjects, manage sessions, see booked students |
| Admin | Tutor directory, reservation history with filters, top-helper chart |
| Rules | No overlapping tutors, students or rooms; capacity enforced |
| Reminders | Email one hour ahead, sent by a Windows task every 5 minutes |

## Automated tests

| Suite | Passed |
|---|---|
| Registration and email verification | 31 |
| Login, sessions, roles | 44 |
| Tutor registration and availability | 46 |
| Search, booking, cancellation, simultaneous requests | 37 |
| Admin | 28 |
| Reminders (no email sent) | 18 |
| Flutter (1 live test skipped) | 47 |

`flutter analyze` reports no issues and `database/checks.sql` returns no rows.

## Manual tests in Chrome

| Scenario | Result |
|---|---|
| Registration with real email code, login, persistence, logout | Passed |
| Tutor, student and admin panels; overlap rejection; cancellation | Passed |
| Second tutor (room clash, full session seen by another user) | **Not manually tested** (covered by automated tests) |
| Real reminder emails sent by hand | Passed: both received |
| Scheduled reminder, temporary test session | Passed: the task sent two by itself and the next run sent none. Arrival of these two not yet confirmed |

## Not completed

| Item | State |
|---|---|
| Online hosting of the PHP API and database | Not done; [notes](deployment.md) |
| Physical-phone deployment | Not done; the Android project is kept unchanged |
| Android notifications | Code exists, never built or run |

The written specification asks for online hosting and a phone; this submission
relies on the instructor's acceptance of a local demonstration.

## Known limitations

- Reminders need the computer on and signed in, MariaDB running and internet.
- Tutors cannot stop being tutors or cancel a session that has bookings.
- Filtering by time window requires choosing a date.
- In a browser the login token is stored less safely than on a phone.
- Top-helper figures count bookings, not attendance.
- The local MariaDB `root` account has no password (XAMPP's default); the
  server listens on this computer only.
