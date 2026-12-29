# PeerConnect

Peer Study & Tutoring Slot Reservation System (CSCI 410, Project 2, Version 1).

Students search for tutoring sessions and reserve seats, peer tutors publish
availability, and an administrator reviews activity. The server prevents
overlaps, double-booked rooms and over-capacity bookings.

| Folder | Contents |
|---|---|
| `app/` | Flutter app (runs in Chrome; Android project not yet built) |
| `api/` | PHP REST API |
| `database/` | `schema.sql`, `seed.sql`, integrity checks |
| `scripts/` | start the app, reminder task, optional deployment helpers |
| `docs/` | design notes and guides |

## Status

A local demonstration in **Chrome with XAMPP**, accepted by the instructor.
It is not hosted online, and the Android project has not been built or tested on
a phone. See [the status report](docs/status.md).

## Guides

- [Start and stop](docs/run.md) and [submission checklist](docs/submission.md)
- [First-time setup](docs/local-setup.md) and [email setup](docs/smtp-setup.md)
- [Manual test workflow](docs/testing.md)
- [Database design](docs/database.md) and [reminders](docs/reminders.md)
- [Online hosting (optional)](docs/deployment.md)

## Run

Start Apache and MySQL in XAMPP, then:

    powershell -ExecutionPolicy Bypass -File scripts\start-app.ps1

Tests, from `app/`: `flutter analyze` and `flutter test`.
